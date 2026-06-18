import 'dart:ui';

import 'package:image/image.dart' as img;

/// Measures blur within a region of interest rather than the whole frame.
///
/// The package's blur detector weights the *worst* 3×3 cell heavily, so a
/// portrait-mode photo with a tack-sharp center but intentionally blurred
/// (bokeh) corners gets wrongly flagged as blurry. For an ingredient reader
/// only the sharpness of the text matters — so we measure blur inside the text
/// region (or the image center when there's no text yet) and ignore the edges.
///
/// The math mirrors the package's `_calculateRegionBlur` (Laplacian variance +
/// average gradient, same normalization) so the result stays on the same 0..1
/// scale as `AnalysisResult.blurScore`.
class RegionSharpness {
  const RegionSharpness();

  /// Blur (0 = sharp, 1 = very blurry) measured only inside [region].
  double blurInRegion(img.Image image, Rect region) {
    final gray = img.grayscale(image);
    final x0 = region.left.floor().clamp(0, gray.width - 1).toInt();
    final y0 = region.top.floor().clamp(0, gray.height - 1).toInt();
    final x1 = region.right.ceil().clamp(0, gray.width).toInt();
    final y1 = region.bottom.ceil().clamp(0, gray.height).toInt();
    return _blur(gray, x0, y0, x1, y1);
  }

  /// Blur over the central [centerFraction] of the image — used when no text
  /// region is available (a product shot, or the live preview before OCR).
  double centerWeightedBlur(img.Image image, {double centerFraction = 0.6}) {
    final gray = img.grayscale(image);
    final marginX = (gray.width * (1 - centerFraction) / 2).round();
    final marginY = (gray.height * (1 - centerFraction) / 2).round();
    return _blur(
      gray,
      marginX,
      marginY,
      gray.width - marginX,
      gray.height - marginY,
    );
  }

  double _blur(img.Image gray, int x0, int y0, int x1, int y1) {
    double mean = 0;
    var count = 0;
    double totalGradient = 0;
    var gradientCount = 0;

    for (var y = y0 + 1; y < y1 - 1; y++) {
      for (var x = x0 + 1; x < x1 - 1; x++) {
        final c = gray.getPixel(x, y).r.toInt();
        final r = gray.getPixel(x + 1, y).r.toInt();
        final b = gray.getPixel(x, y + 1).r.toInt();
        final l = gray.getPixel(x - 1, y).r.toInt();
        final t = gray.getPixel(x, y - 1).r.toInt();
        final laplacian = (c * 4 - r - b - l - t).abs().toDouble();
        mean += laplacian;
        count++;
        final gx = (r - c).abs().toDouble();
        final gy = (b - c).abs().toDouble();
        totalGradient += (gx + gy) / 2.0;
        gradientCount++;
      }
    }
    if (count == 0) return 0.5;
    mean /= count;

    double variance = 0;
    for (var y = y0 + 1; y < y1 - 1; y++) {
      for (var x = x0 + 1; x < x1 - 1; x++) {
        final c = gray.getPixel(x, y).r.toInt();
        final r = gray.getPixel(x + 1, y).r.toInt();
        final b = gray.getPixel(x, y + 1).r.toInt();
        final l = gray.getPixel(x - 1, y).r.toInt();
        final t = gray.getPixel(x, y - 1).r.toInt();
        final laplacian = (c * 4 - r - b - l - t).abs().toDouble();
        variance += (laplacian - mean) * (laplacian - mean);
      }
    }
    variance /= count;

    final avgGradient = gradientCount > 0 ? totalGradient / gradientCount : 0.0;
    final varianceBlur = 1.0 - (variance / 100.0).clamp(0.0, 1.0);
    final gradientBlur = 1.0 - (avgGradient / 30.0).clamp(0.0, 1.0);
    return ((varianceBlur * 0.4) + (gradientBlur * 0.6)).clamp(0.0, 1.0);
  }
}
