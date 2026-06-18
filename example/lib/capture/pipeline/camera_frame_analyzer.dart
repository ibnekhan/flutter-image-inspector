import 'dart:io';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/live_gate_result.dart';

/// Analyzes a single live camera frame and produces a [LiveGateResult].
///
/// Framing/sharpness signals come from ML Kit's output (boxes + per-line
/// confidence) so there's no raw-plane math there, and the metrics are
/// rotation-invariant (coverage + edge-touch). Glare is the one signal that
/// needs pixels, so we sample the luma of the center region directly.
class CameraFrameAnalyzer {
  CameraFrameAnalyzer();

  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  // Live-gate thresholds — first-pass values, calibrate on a real device.
  static const int _minChars = 8;
  static const double _minCoverage = 0.05; // text area / frame area
  static const double _minConfidence = 0.6;
  static const double _edgeMarginFraction = 0.02;
  static const double _maxGlare = 0.05; // blown fraction of center region

  Future<LiveGateResult?> analyze(
    CameraImage image,
    CameraController controller,
    CameraDescription camera,
  ) async {
    final inputImage = _toInputImage(image, controller, camera);
    if (inputImage == null) return null;

    final RecognizedText recognized = await _recognizer.processImage(inputImage);

    final frameW = image.width.toDouble();
    final frameH = image.height.toDouble();
    final frameArea = frameW * frameH;
    final margin = (frameW < frameH ? frameW : frameH) * _edgeMarginFraction;

    var textArea = 0.0;
    var charCount = 0;
    var confWeighted = 0.0;
    var confTotal = 0.0;
    var touchesEdge = false;

    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final box = line.boundingBox;
        textArea += box.width * box.height;
        final len = line.text.trim().length;
        charCount += len;
        final c = line.confidence;
        if (c != null && len > 0) {
          confWeighted += c * len;
          confTotal += len;
        }
        if (box.left <= margin ||
            box.top <= margin ||
            box.right >= frameW - margin ||
            box.bottom >= frameH - margin) {
          touchesEdge = true;
        }
      }
    }

    final glareFraction = _glareFraction(image);

    final hasText = charCount >= _minChars;
    final coverage = frameArea > 0 ? textArea / frameArea : 0.0;
    final fillOk = coverage >= _minCoverage;
    final notCutOff = !touchesEdge;
    final glareOk = glareFraction < _maxGlare;
    final confidence = confTotal > 0 ? confWeighted / confTotal : null;
    final readable = (confidence ?? 0) >= _minConfidence;

    return LiveGateResult(
      hasText: hasText,
      fillOk: fillOk,
      notCutOff: notCutOff,
      glareOk: glareOk,
      readable: readable,
      confidence: confidence,
      coverage: coverage,
      glareFraction: glareFraction,
      hint: _hint(hasText, notCutOff, glareOk, fillOk, readable),
      readyToCapture:
          hasText && notCutOff && glareOk && fillOk && readable,
    );
  }

  String _hint(
    bool hasText,
    bool notCutOff,
    bool glareOk,
    bool fillOk,
    bool readable,
  ) {
    if (!hasText) return 'Point at the ingredient list';
    if (!notCutOff) return 'Text is at the edge — pull back a little';
    if (!glareOk) return 'Reduce glare — tilt the label slightly';
    if (!fillOk) return 'Move closer';
    if (!readable) return 'Hold steady…';
    return 'Hold still — capturing…';
  }

  /// Fraction of the center region (where the label should be) that is blown
  /// out to near-white. Reads luma straight from the frame: the Y plane on
  /// Android (nv21) or computed from BGRA on iOS.
  double _glareFraction(CameraImage image) {
    final plane = image.planes.first;
    final bytes = plane.bytes;
    final rowStride = plane.bytesPerRow;
    final w = image.width;
    final h = image.height;
    final x0 = (w * 0.2).round();
    final x1 = (w * 0.8).round();
    final y0 = (h * 0.2).round();
    final y1 = (h * 0.8).round();
    const step = 4;

    var blown = 0;
    var total = 0;
    if (Platform.isAndroid) {
      for (var y = y0; y < y1; y += step) {
        final rowStart = y * rowStride;
        for (var x = x0; x < x1; x += step) {
          total++;
          if (bytes[rowStart + x] >= 252) blown++;
        }
      }
    } else {
      for (var y = y0; y < y1; y += step) {
        final rowStart = y * rowStride;
        for (var x = x0; x < x1; x += step) {
          final i = rowStart + x * 4;
          final luma = 0.114 * bytes[i] + 0.587 * bytes[i + 1] + 0.299 * bytes[i + 2];
          total++;
          if (luma >= 252) blown++;
        }
      }
    }
    return total > 0 ? blown / total : 0.0;
  }

  /// Builds an ML Kit [InputImage] from a camera frame with correct rotation.
  /// Returns null for unsupported formats (then the frame is simply skipped).
  InputImage? _toInputImage(
    CameraImage image,
    CameraController controller,
    CameraDescription camera,
  ) {
    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else {
      final compensation = _orientations[controller.value.deviceOrientation];
      if (compensation == null) return null;
      final rotationCompensation =
          camera.lensDirection == CameraLensDirection.front
              ? (sensorOrientation + compensation) % 360
              : (sensorOrientation - compensation + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
    }
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  void dispose() => _recognizer.close();
}
