import 'dart:io';

import 'package:image/image.dart' as img;

/// An image with its EXIF orientation baked into the pixels.
class NormalizedImage {
  const NormalizedImage(this.file, this.image, this.width, this.height);

  final File file;

  /// The decoded, orientation-baked image — kept so callers can run their own
  /// pixel analysis (e.g. region sharpness) without decoding a second time.
  final img.Image image;

  final int width;
  final int height;
}

/// Bakes EXIF orientation into the pixels and re-encodes to a temp JPEG.
///
/// Why this matters: the `image` package's `decodeImage` does **not** apply
/// EXIF orientation, but ML Kit's `InputImage.fromFilePath` does. Feeding the
/// raw file to both would make the pixel analysis and the OCR disagree on
/// orientation for any rotated photo (very common from phone cameras).
/// Normalizing up front guarantees both stages see identical pixels.
class OrientationNormalizer {
  const OrientationNormalizer();

  Future<NormalizedImage> normalize(File src, Directory workDir) async {
    final bytes = await src.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw Exception('Could not decode image: ${src.path}');
    }

    // Apply the EXIF rotation, then drop the metadata so downstream readers
    // don't rotate a second time.
    final baked = img.bakeOrientation(decoded);
    final jpg = img.encodeJpg(baked, quality: 95);

    final out = File(
      '${workDir.path}/ingredient_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await out.writeAsBytes(jpg, flush: true);

    return NormalizedImage(out, baked, baked.width, baked.height);
  }
}
