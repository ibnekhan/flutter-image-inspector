/// Result of validating a product photo. Product shots get only a framing /
/// sharpness check — no OCR or text gates.
class ProductCaptureResult {
  const ProductCaptureResult({
    required this.imagePath,
    required this.width,
    required this.height,
    required this.regionBlur,
    required this.sharp,
  });

  /// The original captured/picked file (Flutter applies EXIF orientation on
  /// display, so we keep full quality for submission).
  final String imagePath;
  final int width;
  final int height;

  /// Center-region blur, 0 (sharp) … 1 (very blurry).
  final double regionBlur;

  /// Whether the product is sharp enough to keep.
  final bool sharp;
}
