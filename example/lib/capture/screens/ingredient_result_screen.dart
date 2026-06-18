import 'dart:io';

import 'package:flutter/material.dart';

import '../models/ingredient_capture_result.dart';

/// Shows the validated ingredient image with an overlay (detected region +
/// cut-off edges), the per-gate verdict, and the extracted text.
class IngredientResultScreen extends StatelessWidget {
  const IngredientResultScreen({super.key, required this.result});

  final IngredientCaptureResult result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Result'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StatusBanner(result: result),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: result.imageWidth / result.imageHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.file(File(result.imagePath), fit: BoxFit.fill),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: _OverlayPainter(result)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _GateList(gates: result.gates),
          const SizedBox(height: 16),
          _ReadabilityCard(breakdown: result.readability),
          const SizedBox(height: 16),
          _ExtractedText(text: result.extractedText),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.refresh),
              label: const Text('Scan another'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.result});

  final IngredientCaptureResult result;

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final IconData icon;
    late final String title;

    if (!result.passed) {
      color = Colors.red;
      icon = Icons.error;
      title = 'Recapture needed — fix the issues below.';
    } else if (result.hasWarnings) {
      color = Colors.orange;
      icon = Icons.warning_amber;
      title = 'Captured, with minor warnings.';
    } else {
      color = Colors.green;
      icon = Icons.check_circle;
      title = 'Ingredients captured clearly.';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _GateList extends StatelessWidget {
  const _GateList({required this.gates});

  final List<CaptureGate> gates;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (final gate in gates)
            ListTile(
              leading: Icon(
                gate.passed
                    ? Icons.check_circle
                    : (gate.isCritical ? Icons.cancel : Icons.warning_amber),
                color: gate.passed
                    ? Colors.green
                    : (gate.isCritical ? Colors.red : Colors.orange),
              ),
              title: Text(gate.label),
              subtitle: Text(gate.message),
            ),
        ],
      ),
    );
  }
}

class _ExtractedText extends StatelessWidget {
  const _ExtractedText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final hasText = text.trim().isNotEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Extracted text',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (hasText)
              SelectableText(text)
            else
              const Text(
                'No text extracted.',
                style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shows the OCR-aware readability score and its component signals, so the
/// blend can be eyeballed and calibrated against real photos.
class _ReadabilityCard extends StatelessWidget {
  const _ReadabilityCard({required this.breakdown});

  final ReadabilityBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Readability',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  '${(breakdown.effective * 100).round()}%',
                  style:
                      const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _bar('Confidence', breakdown.confidence),
            _bar('Lexical', breakdown.lexical),
            _bar('Amount', breakdown.amount),
            _bar('Sharpness', breakdown.sharpness),
          ],
        ),
      ),
    );
  }

  Widget _bar(String label, double? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value ?? 0,
                minHeight: 8,
                backgroundColor: Colors.black12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 48,
            child: Text(
              value == null ? 'n/a' : '${(value * 100).round()}%',
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints the detected ingredient region, the faint per-block boxes, and a
/// thick red line on any edge where text is cut off. All ML Kit coordinates
/// are in normalized-image pixels, so we scale by (paint width / image width).
class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.result);

  final IngredientCaptureResult result;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / result.imageWidth;

    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.5);
    for (final box in result.textBoxes) {
      canvas.drawRect(_scaled(box.rect, scale), boxPaint);
    }

    final region = result.ingredientRegion;
    if (region != null) {
      final color = !result.passed
          ? Colors.redAccent
          : (result.hasWarnings ? Colors.orangeAccent : Colors.greenAccent);
      final regionPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(_scaled(region, scale), const Radius.circular(8)),
        regionPaint,
      );
    }

    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = Colors.red;
    for (final edge in result.cutOffEdges) {
      switch (edge) {
        case 'top':
          canvas.drawLine(Offset.zero, Offset(size.width, 0), edgePaint);
          break;
        case 'bottom':
          canvas.drawLine(
            Offset(0, size.height),
            Offset(size.width, size.height),
            edgePaint,
          );
          break;
        case 'left':
          canvas.drawLine(Offset.zero, Offset(0, size.height), edgePaint);
          break;
        case 'right':
          canvas.drawLine(
            Offset(size.width, 0),
            Offset(size.width, size.height),
            edgePaint,
          );
          break;
      }
    }
  }

  Rect _scaled(Rect r, double scale) =>
      Rect.fromLTRB(r.left * scale, r.top * scale, r.right * scale, r.bottom * scale);

  @override
  bool shouldRepaint(covariant _OverlayPainter oldDelegate) =>
      oldDelegate.result != result;
}
