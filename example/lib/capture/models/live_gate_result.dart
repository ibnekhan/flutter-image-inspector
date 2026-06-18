/// Per-frame verdict from the live camera analyzer (Phase 2).
///
/// Cheap signals only — ML Kit output plus a center-region glare sample — so it
/// can run a few times per second on the camera stream.
class LiveGateResult {
  const LiveGateResult({
    required this.hasText,
    required this.fillOk,
    required this.notCutOff,
    required this.glareOk,
    required this.readable,
    required this.confidence,
    required this.coverage,
    required this.glareFraction,
    required this.hint,
    required this.readyToCapture,
  });

  final bool hasText;
  final bool fillOk;
  final bool notCutOff;
  final bool glareOk;
  final bool readable;

  /// Length-weighted mean ML Kit line confidence (null if none reported).
  final double? confidence;

  /// Fraction of the frame covered by recognized text boxes.
  final double coverage;

  /// Fraction of the center region that is blown out by glare.
  final double glareFraction;

  /// The single highest-priority instruction to show the user.
  final String hint;

  /// True when every capture gate currently passes.
  final bool readyToCapture;
}
