import '../models/ingredient_capture_result.dart';

/// Computes an OCR-aware readability score.
///
/// The package's own `readabilityScore` is effectively whole-image sharpness
/// (plus a harsh compression penalty) — it never looks at what the OCR read,
/// and a blurred background or an efficiently-compressed file tanks it. This
/// scorer instead blends evidence from the recognition result — confidence,
/// lexical plausibility, amount of text — with the *region* sharpness (text
/// area only), so backgrounds and compression no longer drive the verdict.
class ReadabilityScorer {
  const ReadabilityScorer();

  // Blend weights when ML Kit reports confidence (sum to 1.0).
  static const double _wConfidence = 0.45;
  static const double _wLexicalWithConf = 0.20;
  static const double _wAmountWithConf = 0.15;
  static const double _wSharpWithConf = 0.20;

  // Fallback weights when confidence is unavailable (sum to 1.0).
  static const double _wLexicalNoConf = 0.45;
  static const double _wAmountNoConf = 0.25;
  static const double _wSharpNoConf = 0.30;

  /// Characters of real text we'd expect from a well-framed ingredient panel.
  static const double _amountTargetChars = 150;

  /// [sharpness] is the text-region sharpness (1 − region blur), 0..1.
  ReadabilityBreakdown score({
    required List<OcrLine> lines,
    required String text,
    required double sharpness,
  }) {
    final confidence = _confidence(lines);
    final lexical = _lexical(text);
    final amount = _amount(text);

    final double effective;
    if (confidence != null) {
      effective = confidence * _wConfidence +
          lexical * _wLexicalWithConf +
          amount * _wAmountWithConf +
          sharpness * _wSharpWithConf;
    } else {
      effective = lexical * _wLexicalNoConf +
          amount * _wAmountNoConf +
          sharpness * _wSharpNoConf;
    }

    return ReadabilityBreakdown(
      effective: effective.clamp(0.0, 1.0),
      confidence: confidence,
      lexical: lexical,
      amount: amount,
      sharpness: sharpness,
    );
  }

  /// Length-weighted mean confidence over the lines that reported one. Returns
  /// null when no line had a confidence (so callers can fall back).
  double? _confidence(List<OcrLine> lines) {
    var weighted = 0.0;
    var total = 0.0;
    for (final line in lines) {
      final c = line.confidence;
      if (c == null) continue;
      final w = line.text.trim().length.toDouble();
      if (w <= 0) continue;
      weighted += c * w;
      total += w;
    }
    if (total == 0) return null;
    return (weighted / total).clamp(0.0, 1.0);
  }

  /// Fraction of whitespace tokens that look like real words or measurements
  /// (e.g. "sugar", "12g", "100%") rather than OCR noise ("|", "z~", "..").
  double _lexical(String text) {
    final tokens = text
        .split(RegExp(r'\s+'))
        .where((t) => t.trim().isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) return 0;

    var plausible = 0;
    for (final raw in tokens) {
      // Strip leading/trailing punctuation, keep % for measurements.
      final t = raw.replaceAll(RegExp(r'^[^\w%]+|[^\w%]+$'), '');
      if (t.isEmpty) continue;
      final hasDigit = RegExp(r'\d').hasMatch(t);
      final letters = RegExp(r'[A-Za-z]').allMatches(t).length;
      final letterRatio = letters / t.length;
      final looksLikeWord = t.length >= 2 && letterRatio >= 0.6;
      if (hasDigit || looksLikeWord) plausible++;
    }
    return (plausible / tokens.length).clamp(0.0, 1.0);
  }

  /// Saturating measure of how much real text was recognized.
  double _amount(String text) {
    final meaningful = RegExp(r'[A-Za-z0-9]').allMatches(text).length;
    return (meaningful / _amountTargetChars).clamp(0.0, 1.0);
  }
}
