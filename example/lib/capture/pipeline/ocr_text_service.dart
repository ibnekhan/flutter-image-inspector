import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/ingredient_capture_result.dart';

/// Result of a direct ML Kit text-recognition pass.
class OcrOutcome {
  const OcrOutcome(this.text, this.boxes, this.lines);

  /// Text assembled in reading order.
  final String text;

  /// Block-level bounding boxes in image pixel coordinates.
  final List<TextBox> boxes;

  /// Line-level results with per-line confidence (used for readability).
  final List<OcrLine> lines;
}

/// Thin wrapper around ML Kit's [TextRecognizer].
///
/// We run ML Kit directly (rather than relying on the package's internal OCR)
/// because the package exposes only scalar results — we need the bounding
/// boxes (for cut-off + region) and the per-line confidence (for readability).
class OcrTextService {
  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  Future<OcrOutcome> recognize(String filePath) async {
    final input = InputImage.fromFilePath(filePath);
    final RecognizedText recognized = await _recognizer.processImage(input);

    final boxes = <TextBox>[];
    final lines = <OcrLine>[];
    for (final block in recognized.blocks) {
      boxes.add(TextBox(block.boundingBox, block.text));
      for (final line in block.lines) {
        lines.add(OcrLine(line.text, line.confidence, line.boundingBox));
      }
    }

    // ML Kit returns blocks roughly top-to-bottom, but sort defensively so the
    // assembled text reads naturally even on multi-column labels.
    boxes.sort((a, b) {
      final dy = a.rect.top.compareTo(b.rect.top);
      return dy != 0 ? dy : a.rect.left.compareTo(b.rect.left);
    });

    final text = boxes.map((b) => b.text).join('\n');
    return OcrOutcome(text, boxes, lines);
  }

  void dispose() => _recognizer.close();
}
