import 'dart:ui';

import '../models/ingredient_capture_result.dart';

/// Detects cut-off text and the ingredient region from ML Kit bounding boxes.
///
/// This replaces the package's pixel-contrast edge heuristic: a recognized
/// text block whose box is flush against the frame edge is a far truer signal
/// of clipped text than "there is high-contrast content near the border"
/// (which fires on logos, barcodes, seams and colored borders too).
class CutoffDetector {
  const CutoffDetector({this.marginFraction = 0.012});

  /// A text box within this fraction of the shorter image side from an edge is
  /// considered to be touching that edge.
  final double marginFraction;

  /// Returns the edges (`top`/`bottom`/`left`/`right`) where text is clipped.
  List<String> detect(List<TextBox> boxes, int width, int height) {
    if (boxes.isEmpty) return const [];

    final margin = (width < height ? width : height) * marginFraction;
    final edges = <String>{};
    for (final box in boxes) {
      if (box.rect.left <= margin) edges.add('left');
      if (box.rect.top <= margin) edges.add('top');
      if (box.rect.right >= width - margin) edges.add('right');
      if (box.rect.bottom >= height - margin) edges.add('bottom');
    }

    return ['top', 'bottom', 'left', 'right']
        .where(edges.contains)
        .toList(growable: false);
  }

  /// The padded union of all text boxes — the detected ingredient area.
  Rect? ingredientRegion(
    List<TextBox> boxes,
    int width,
    int height, {
    double padFraction = 0.03,
  }) {
    if (boxes.isEmpty) return null;

    var left = double.infinity;
    var top = double.infinity;
    var right = 0.0;
    var bottom = 0.0;
    for (final box in boxes) {
      if (box.rect.left < left) left = box.rect.left;
      if (box.rect.top < top) top = box.rect.top;
      if (box.rect.right > right) right = box.rect.right;
      if (box.rect.bottom > bottom) bottom = box.rect.bottom;
    }

    final pad = (width < height ? width : height) * padFraction;
    final w = width.toDouble();
    final h = height.toDouble();
    return Rect.fromLTRB(
      (left - pad).clamp(0.0, w).toDouble(),
      (top - pad).clamp(0.0, h).toDouble(),
      (right + pad).clamp(0.0, w).toDouble(),
      (bottom + pad).clamp(0.0, h).toDouble(),
    );
  }
}
