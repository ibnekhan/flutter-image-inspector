import 'dart:ui' show Rect;

import 'package:image/image.dart' as img;

/// Result of inspecting a region for specular glare.
class GlareReport {
  const GlareReport({required this.fraction, required this.glareOverText});

  /// Fraction of the inspected region that is "blown out" (0..1).
  final double fraction;

  /// True when that fraction is high enough to be harming the text.
  final bool glareOverText;
}

/// Detects specular glare washing out text.
///
/// Glare clips pixels to near-pure-white *and* flattens local contrast — a
/// blown highlight is a uniform bright blob, unlike crisp text on a bright
/// label (which has high contrast at letter edges). We therefore count pixels
/// that are both very bright AND surrounded by bright neighbours, which avoids
/// false-flagging a legitimately white-but-readable label.
class GlareDetector {
  const GlareDetector({
    this.saturationLevel = 252,
    this.neighborLevel = 248,
    this.maxGlareFraction = 0.12,
  });

  final int saturationLevel;
  final int neighborLevel;
  final double maxGlareFraction;

  GlareReport analyze(img.Image image, Rect region) {
    final gray = img.grayscale(image);
    final x0 = region.left.floor().clamp(0, gray.width - 1).toInt();
    final y0 = region.top.floor().clamp(0, gray.height - 1).toInt();
    final x1 = region.right.ceil().clamp(0, gray.width).toInt();
    final y1 = region.bottom.ceil().clamp(0, gray.height).toInt();

    var blown = 0;
    var total = 0;
    for (var y = y0 + 1; y < y1 - 1; y += 2) {
      for (var x = x0 + 1; x < x1 - 1; x += 2) {
        total++;
        if (gray.getPixel(x, y).r.toInt() < saturationLevel) continue;
        final right = gray.getPixel(x + 1, y).r.toInt();
        final left = gray.getPixel(x - 1, y).r.toInt();
        final down = gray.getPixel(x, y + 1).r.toInt();
        final up = gray.getPixel(x, y - 1).r.toInt();
        if (right >= neighborLevel &&
            left >= neighborLevel &&
            down >= neighborLevel &&
            up >= neighborLevel) {
          blown++;
        }
      }
    }

    final fraction = total > 0 ? blown / total : 0.0;
    return GlareReport(
      fraction: fraction,
      glareOverText: fraction > maxGlareFraction,
    );
  }
}
