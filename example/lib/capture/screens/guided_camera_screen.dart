import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../models/capture_mode.dart';
import '../models/live_gate_result.dart';
import '../pipeline/camera_frame_analyzer.dart';

/// Live guided capture. Returns the captured photo as a `File` via
/// `Navigator.pop` (or null if the user backs out) — validation happens in the
/// session provider, not here.
///
/// - [CaptureMode.ingredients]: throttled stream → real-time gates → auto-capture.
/// - [CaptureMode.product]: centering guide + manual shutter, no text gates.
class GuidedCameraScreen extends StatefulWidget {
  const GuidedCameraScreen({super.key, required this.mode});

  final CaptureMode mode;

  @override
  State<GuidedCameraScreen> createState() => _GuidedCameraScreenState();
}

class _GuidedCameraScreenState extends State<GuidedCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  CameraDescription? _camera;
  CameraFrameAnalyzer? _analyzer;
  String? _error;

  bool _busy = false;
  bool _capturing = false;
  bool _streaming = false;
  int _goodStreak = 0;
  DateTime _lastRun = DateTime.fromMillisecondsSinceEpoch(0);
  LiveGateResult? _gate;

  bool get _isIngredients => widget.mode == CaptureMode.ingredients;

  static const Duration _analyzeInterval = Duration(milliseconds: 300);
  static const int _requiredGoodFrames = 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_isIngredients) _analyzer = CameraFrameAnalyzer();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _error = 'No camera available on this device.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup:
            Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      _controller = controller;
      _camera = back;
      if (_isIngredients) await _startStream();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start the camera: $e');
    }
  }

  Future<void> _startStream() async {
    final controller = _controller;
    if (controller == null || _streaming) return;
    await controller.startImageStream(_onFrame);
    _streaming = true;
  }

  Future<void> _stopStream() async {
    final controller = _controller;
    if (controller == null || !_streaming) return;
    await controller.stopImageStream();
    _streaming = false;
  }

  void _onFrame(CameraImage image) {
    if (_busy || _capturing || !mounted) return;
    final now = DateTime.now();
    if (now.difference(_lastRun) < _analyzeInterval) return;
    _busy = true;
    _lastRun = now;
    _analyzeFrame(image);
  }

  Future<void> _analyzeFrame(CameraImage image) async {
    try {
      final controller = _controller;
      final camera = _camera;
      final analyzer = _analyzer;
      if (controller == null || camera == null || analyzer == null) return;

      final gate = await analyzer.analyze(image, controller, camera);
      if (gate == null || !mounted || _capturing) return;

      setState(() => _gate = gate);
      if (gate.readyToCapture) {
        _goodStreak++;
        if (_goodStreak >= _requiredGoodFrames) {
          await _capture();
        }
      } else {
        _goodStreak = 0;
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _capture() async {
    if (_capturing) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    _capturing = true;
    _goodStreak = 0;
    if (mounted) setState(() {});
    try {
      if (_streaming) await _stopStream();
      final shot = await controller.takePicture();
      if (!mounted) return;
      Navigator.pop(context, File(shot.path));
    } catch (e) {
      if (!mounted) return;
      _capturing = false;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capture failed: $e'), backgroundColor: Colors.red),
      );
      if (_isIngredients) await _startStream();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _streaming = false;
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _analyzer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_isIngredients ? 'Scan Ingredients' : 'Product Photo'),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
          : (controller == null || !controller.value.isInitialized)
              ? const Center(child: CircularProgressIndicator())
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    _preview(controller),
                    if (_isIngredients)
                      _GuidedOverlay(gate: _gate)
                    else
                      const _ProductGuideOverlay(),
                    Positioned(
                      bottom: 32,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _ShutterButton(onTap: _capturing ? null : _capture),
                      ),
                    ),
                    if (_capturing)
                      const ColoredBox(
                        color: Color(0x99000000),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
    );
  }

  /// Full-bleed preview that fills the screen without distortion (the preview
  /// size is reported landscape, so we swap dimensions for the portrait view).
  Widget _preview(CameraController controller) {
    final size = controller.value.previewSize;
    if (size == null) return const ColoredBox(color: Colors.black);
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

/// Real-time hint + gate-colored frame for ingredient capture.
class _GuidedOverlay extends StatelessWidget {
  const _GuidedOverlay({required this.gate});

  final LiveGateResult? gate;

  @override
  Widget build(BuildContext context) {
    final ready = gate?.readyToCapture ?? false;
    final Color frameColor = ready
        ? Colors.greenAccent
        : (gate == null ? Colors.white70 : Colors.amber);
    final hint = gate?.hint ?? 'Point at the ingredient list';

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            color: ready ? Colors.green.shade700 : Colors.black54,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (ready) ...[
                  const Icon(Icons.check_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Center(
          child: FractionallySizedBox(
            widthFactor: 0.86,
            heightFactor: 0.6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: frameColor, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Centering guide for product photos: a rule-of-thirds grid plus a center
/// target box and crosshair to keep the product centered.
class _ProductGuideOverlay extends StatelessWidget {
  const _ProductGuideOverlay();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            color: Colors.black54,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: const Text(
              'Center the product in the frame, then tap to capture.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
        Positioned.fill(child: CustomPaint(painter: _ProductGuidePainter())),
      ],
    );
  }
}

class _ProductGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(Offset(size.width / 3, 0), Offset(size.width / 3, size.height), grid);
    canvas.drawLine(Offset(2 * size.width / 3, 0), Offset(2 * size.width / 3, size.height), grid);
    canvas.drawLine(Offset(0, size.height / 3), Offset(size.width, size.height / 3), grid);
    canvas.drawLine(Offset(0, 2 * size.height / 3), Offset(size.width, 2 * size.height / 3), grid);

    final cx = size.width / 2;
    final cy = size.height / 2;
    final half = size.width * 0.32;
    final target = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white70;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: half * 2, height: half * 2),
        const Radius.circular(12),
      ),
      target,
    );
    canvas.drawLine(Offset(cx - 16, cy), Offset(cx + 16, cy), target);
    canvas.drawLine(Offset(cx, cy - 16), Offset(cx, cy + 16), target);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 74,
        height: 74,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onTap == null ? Colors.white38 : Colors.white,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: const Icon(Icons.camera_alt, color: Colors.black54),
      ),
    );
  }
}
