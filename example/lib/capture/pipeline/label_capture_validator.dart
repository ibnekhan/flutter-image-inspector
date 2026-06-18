import 'dart:io';

import 'package:flutter_image_inspector/flutter_image_inspector.dart';
import 'package:image/image.dart' as img;

import '../models/ingredient_capture_result.dart';
import '../models/product_capture_result.dart';
import 'cutoff_detector.dart';
import 'glare_detector.dart';
import 'ocr_text_service.dart';
import 'orientation_normalizer.dart';
import 'readability_scorer.dart';
import 'region_sharpness.dart';

/// Runs the full ingredient-image pipeline and decides whether the capture is
/// good enough to read: normalize → score → locate text → gate.
///
/// This is the single validator shared by every source (gallery, OS camera,
/// and the live guided camera), so quality is judged identically regardless of
/// where the image came from.
class LabelCaptureValidator {
  LabelCaptureValidator();

  final ImageAnalysisService _analysis = ImageAnalysisService();
  final OcrTextService _ocr = OcrTextService();
  final OrientationNormalizer _normalizer = const OrientationNormalizer();
  final CutoffDetector _cutoff = const CutoffDetector();
  final ReadabilityScorer _scorer = const ReadabilityScorer();
  final RegionSharpness _sharpness = const RegionSharpness();
  final GlareDetector _glare = const GlareDetector();

  // Gate thresholds. Tuned conservatively for Phase 1; revisit against real
  // ingredient photos in the calibration phase.
  static const double _maxBlurScore = 0.5;
  static const double _minReadability = 0.5;
  static const int _minWords = 2;
  static const double _minTextHeightFraction = 0.012;

  Future<IngredientCaptureResult> validate(
    File image,
    CaptureSource source,
    Directory workDir,
  ) async {
    final normalized = await _normalizer.normalize(image, workDir);
    final path = normalized.file.path;
    final width = normalized.width;
    final height = normalized.height;

    // Package scores. OCR is left off here because we run ML Kit directly
    // below for the boxes and confidence; readability still triggers one
    // internal ML Kit pass for its word-count signal (see CLAUDE.md §3).
    final analysis = await _analysis.analyzeImage(
      imageFilePath: path,
      config: const AnalysisConfig(
        enableBlurDetection: true,
        enableQualityAssessment: true,
        enableReadabilityAssessment: true,
        enableOCR: false,
      ),
    );

    final ocr = await _ocr.recognize(path);
    final cutOffEdges = _cutoff.detect(ocr.boxes, width, height);
    final region = _cutoff.ingredientRegion(ocr.boxes, width, height);

    // Focused sharpness: judge the text region, not the whole frame — so a
    // sharp center isn't penalized for intentionally blurred (bokeh) corners.
    final fromCenter = region == null;
    final regionBlur = fromCenter
        ? _sharpness.centerWeightedBlur(normalized.image)
        : _sharpness.blurInRegion(normalized.image, region);

    // Glare over the text destroys characters that can't be recovered — flag
    // it so the user recaptures at an angle. Only meaningful where text is.
    final glare = region != null
        ? _glare.analyze(normalized.image, region)
        : const GlareReport(fraction: 0, glareOverText: false);

    // Feed the *region* sharpness (text area only) into readability — not the
    // package's whole-image readability — so a blurred background or a heavily
    // compressed file no longer drags the verdict down.
    final readability = _scorer.score(
      lines: ocr.lines,
      text: ocr.text,
      sharpness: (1.0 - regionBlur).clamp(0.0, 1.0),
    );
    final gates = _buildGates(
      ocr,
      cutOffEdges,
      readability,
      regionBlur,
      fromCenter,
      glare,
      height,
    );

    return IngredientCaptureResult(
      source: source,
      imagePath: path,
      imageWidth: width,
      imageHeight: height,
      analysis: analysis,
      extractedText: ocr.text,
      textBoxes: ocr.boxes,
      ingredientRegion: region,
      cutOffEdges: cutOffEdges,
      regionBlur: regionBlur,
      regionBlurFromCenter: fromCenter,
      glareFraction: glare.fraction,
      readability: readability,
      gates: gates,
    );
  }

  List<CaptureGate> _buildGates(
    OcrOutcome ocr,
    List<String> cutOffEdges,
    ReadabilityBreakdown readability,
    double regionBlur,
    bool fromCenter,
    GlareReport glare,
    int imageHeight,
  ) {
    final trimmed = ocr.text.trim();
    final wordCount =
        trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;

    var medianHeight = 0.0;
    if (ocr.boxes.isNotEmpty) {
      final heights = ocr.boxes.map((b) => b.rect.height).toList()..sort();
      medianHeight = heights[heights.length ~/ 2];
    }
    final textHeightFraction = imageHeight > 0 ? medianHeight / imageHeight : 0;

    final hasText = wordCount >= _minWords;
    final sharp = regionBlur <= _maxBlurScore;
    final notCutOff = cutOffEdges.isEmpty;
    final readable = readability.effective >= _minReadability;
    final legible = textHeightFraction >= _minTextHeightFraction;

    final sharpPct = ((1 - regionBlur) * 100).round();
    final areaLabel = fromCenter ? 'center' : 'text area';
    final glarePct = (glare.fraction * 100).round();
    final readablePct = (readability.effective * 100).round();
    final confidenceNote = readability.usedConfidence
        ? ' (OCR confidence ${((readability.confidence ?? 0) * 100).round()}%)'
        : ' (confidence not reported; using text + image cues)';

    return [
      CaptureGate(
        type: CaptureGateType.textPresent,
        isCritical: true,
        passed: hasText,
        label: 'Text detected',
        message: hasText
            ? 'Ingredient text was found.'
            : 'No readable text found — point at the ingredient list.',
      ),
      CaptureGate(
        type: CaptureGateType.sharp,
        isCritical: true,
        passed: sharp,
        label: 'Sharp',
        message: sharp
            ? 'The $areaLabel is sharp ($sharpPct%) — background/edge blur is ignored.'
            : 'The $areaLabel looks blurry ($sharpPct% sharp) — refocus on the text and hold steady.',
      ),
      CaptureGate(
        type: CaptureGateType.notCutOff,
        isCritical: true,
        passed: notCutOff,
        label: 'Not cut off',
        message: notCutOff
            ? 'All text is inside the frame.'
            : 'Text is cut off at: ${cutOffEdges.join(', ')} — reframe so the whole list is visible.',
      ),
      CaptureGate(
        type: CaptureGateType.noGlare,
        isCritical: false,
        passed: !glare.glareOverText,
        label: 'No glare',
        message: glare.glareOverText
            ? 'Glare is washing out ~$glarePct% of the text — recapture at a slight angle so the reflection misses the label.'
            : 'No reflection covering the text.',
      ),
      CaptureGate(
        type: CaptureGateType.readable,
        isCritical: false,
        passed: readable,
        label: 'Readable',
        message: readable
            ? 'Text should read reliably — score $readablePct%$confidenceNote.'
            : 'Low readability ($readablePct%)$confidenceNote — better lighting or a closer shot will help.',
      ),
      CaptureGate(
        type: CaptureGateType.legibleSize,
        isCritical: false,
        passed: legible,
        label: 'Text large enough',
        message: legible
            ? 'Text is large enough to read.'
            : 'Text looks small — move closer or zoom in for reliable OCR.',
      ),
    ];
  }

  /// Lightweight validation for a *product* photo — no OCR or text gates, just
  /// a center-region sharpness check so we don't keep an out-of-focus shot.
  Future<ProductCaptureResult> validateProduct(File image) async {
    final decoded = img.decodeImage(await image.readAsBytes());
    if (decoded == null) {
      throw Exception('Could not decode image: ${image.path}');
    }
    final blur = _sharpness.centerWeightedBlur(decoded);
    return ProductCaptureResult(
      imagePath: image.path,
      width: decoded.width,
      height: decoded.height,
      regionBlur: blur,
      sharp: blur <= _maxBlurScore,
    );
  }

  void dispose() {
    _analysis.dispose();
    _ocr.dispose();
  }
}
