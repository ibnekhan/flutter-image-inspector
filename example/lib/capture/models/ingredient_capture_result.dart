import 'dart:ui';

import 'package:flutter_image_inspector/flutter_image_inspector.dart';

/// Where a candidate image came from.
enum CaptureSource { gallery, camera }

/// The distinct quality checks an ingredient image must satisfy.
enum CaptureGateType { textPresent, sharp, notCutOff, noGlare, readable, legibleSize }

/// A recognized block of text in *normalized-image* pixel coordinates
/// (i.e. after EXIF orientation has been baked in).
class TextBox {
  const TextBox(this.rect, this.text);

  final Rect rect;
  final String text;
}

/// A recognized line of text plus ML Kit's confidence for it.
///
/// [confidence] is null on platforms/models that don't report it (notably some
/// iOS cases), so consumers must degrade gracefully when it's absent.
class OcrLine {
  const OcrLine(this.text, this.confidence, this.rect);

  final String text;
  final double? confidence;
  final Rect rect;
}

/// Transparent breakdown of the OCR-aware readability score, so the verdict can
/// be explained — and the weights calibrated — instead of being a black box.
class ReadabilityBreakdown {
  const ReadabilityBreakdown({
    required this.effective,
    required this.confidence,
    required this.lexical,
    required this.amount,
    required this.sharpness,
  });

  /// Final blended score, 0..1 — this is what the "Readable" gate checks.
  final double effective;

  /// Length-weighted mean ML Kit line confidence (null when unreported).
  final double? confidence;

  /// Fraction of tokens that look like real words/measurements.
  final double lexical;

  /// How much text was recognized, relative to a dense-label target.
  final double amount;

  /// Sharpness of the text region (1 − region blur). Replaces the package's
  /// whole-image quality proxy so blurred backgrounds and aggressive JPEG
  /// compression don't drag readability down.
  final double sharpness;

  bool get usedConfidence => confidence != null;
}

/// The outcome of one quality gate, plus user-facing copy.
///
/// [isCritical] gates must pass for an image to be accepted; non-critical
/// gates surface as warnings only (e.g. "text is a little small").
class CaptureGate {
  const CaptureGate({
    required this.type,
    required this.passed,
    required this.isCritical,
    required this.label,
    required this.message,
  });

  final CaptureGateType type;
  final bool passed;
  final bool isCritical;

  /// Short title, e.g. "Not cut off".
  final String label;

  /// Actionable detail shown to the user (confirmation when passed, guidance
  /// on how to fix it when failed).
  final String message;
}

/// Everything produced by validating + reading a single ingredient image.
class IngredientCaptureResult {
  const IngredientCaptureResult({
    required this.source,
    required this.imagePath,
    required this.imageWidth,
    required this.imageHeight,
    required this.analysis,
    required this.extractedText,
    required this.textBoxes,
    required this.ingredientRegion,
    required this.cutOffEdges,
    required this.regionBlur,
    required this.regionBlurFromCenter,
    required this.glareFraction,
    required this.readability,
    required this.gates,
  });

  final CaptureSource source;

  /// Path to the orientation-normalized image used for both analysis and OCR.
  final String imagePath;
  final int imageWidth;
  final int imageHeight;

  /// Scores from the `flutter_image_inspector` package (blur / quality /
  /// readability proxy).
  final AnalysisResult analysis;

  /// OCR text assembled in reading order (from a direct ML Kit pass).
  final String extractedText;

  /// All recognized text blocks, in normalized-image coordinates.
  final List<TextBox> textBoxes;

  /// Union of all text blocks (padded) — the detected "ingredients" area.
  /// Null when no text was found.
  final Rect? ingredientRegion;

  /// Edges where text touches the frame, derived from the ML Kit boxes.
  final List<String> cutOffEdges;

  /// Blur (0=sharp, 1=very blurry) measured within the text region — or the
  /// image center when no text was found. Peripheral/background blur (e.g.
  /// portrait-mode bokeh) is deliberately excluded.
  final double regionBlur;

  /// True when [regionBlur] used the center fallback (no detected text region).
  final bool regionBlurFromCenter;

  /// Fraction of the text region washed out by glare/specular reflection.
  final double glareFraction;

  /// OCR-aware readability score and its component signals.
  final ReadabilityBreakdown readability;

  final List<CaptureGate> gates;

  /// Accepted only when every *critical* gate passes.
  bool get passed => gates.where((g) => g.isCritical).every((g) => g.passed);

  /// True when at least one non-critical gate failed (minor warnings).
  bool get hasWarnings => gates.any((g) => !g.isCritical && !g.passed);

  /// Gates the user still needs to fix, critical first.
  List<CaptureGate> get failedGates {
    final failed = gates.where((g) => !g.passed).toList();
    failed.sort((a, b) {
      if (a.isCritical == b.isCritical) return 0;
      return a.isCritical ? -1 : 1;
    });
    return failed;
  }
}
