# Coding Patterns — `flutter_image_inspector`

Concrete idioms drawn from this codebase. Imitate these; don't improvise new shapes.

## P1 — Config-driven service with explicit lifecycle

The package's one public service is constructed, called, and disposed by the caller. No singletons, no DI container.

```dart
final service = ImageAnalysisService();          // eager TextRecognizer
try {
  final result = await service.analyzeImage(
    imageFilePath: path,                          // OR imageBytes:
    config: const AnalysisConfig(),               // const — toggles only
  );
} finally {
  service.dispose();                              // always release native handles
}
```

Anything holding a native handle (`TextRecognizer`, `CameraController`, `LabelCaptureValidator`) exposes `dispose()` and its **owner** calls it (the provider disposes the validator; the screen disposes the controller).

## P2 — Immutable value objects with named factories

```dart
const AnalysisConfig();          // domain defaults
const AnalysisConfig.all();      // every flag true
const AnalysisConfig.none();     // every flag false
```

Result/config types are `final`-field, `const`-constructible, logic-free. Derived facts are **computed getters** on the model, not stored fields:

```dart
String get qualityDescription => qualityScore >= 0.8 ? 'High' : /* … */;
```

## P3 — Scoped provider, not global

State lives as close to its use as possible. Create the `ChangeNotifierProvider` at the screen that owns the session, not at the app root:

```dart
// capture_session_screen.dart
ChangeNotifierProvider(
  create: (_) => CaptureSessionProvider(),
  child: const _CaptureSessionView(),
);
```

`main.dart` stays a plain `MaterialApp` — no root provider tree.

## P4 — Async mutation through a single `_run()` gate

Every provider action funnels through one method that owns the processing/error/notify lifecycle:

```dart
Future<void> _run(Future<void> Function() action) async {
  _isProcessing = true; _error = null; notifyListeners();
  try {
    await action();
  } catch (e) {
    _error = e.toString();
  } finally {
    _isProcessing = false; notifyListeners();
  }
}
```

## P5 — `kDebugMode`-gated logging (never bare `print`)

```dart
void _debugLog(String msg) {
  if (kDebugMode) developer.log(msg, name: _logTag);
}
```

`avoid_print` is enforced. **Apply this to the example services too** — they currently log unconditionally (see [CODING_STANDARDS.md](CODING_STANDARDS.md) Finding 2).

## P6 — Temp file: write → use → delete in `finally`

```dart
final dir = await Directory.systemTemp.createTemp('fii_ocr_');
try {
  final f = File('${dir.path}/ocr_image');
  await f.writeAsBytes(bytes, flush: true);
  // … use f.path …
} finally {
  try { await dir.delete(recursive: true); } catch (_) { /* log in debug */ }
}
```

## P7 — Normalize EXIF before any pixel/OCR work

The `image` package ignores EXIF; ML Kit honours it. Bake orientation first so both see the same pixels:

```dart
final baked = img.bakeOrientation(decoded);
// re-encode to a temp JPEG, then analyze + OCR that file
```

## P8 — Region-scoped analysis over whole-image

In the capture pipeline, score blur/glare/readability **inside the detected text region** (`ingredientRegion`), falling back to the center crop when no text is found — so background bokeh doesn't tank the score:

```dart
final region = CutoffDetector.ingredientRegion(boxes, w, h);
final blur = region != null
    ? RegionSharpness.blurInRegion(image, region)
    : RegionSharpness.centerWeightedBlur(image);
```

## P9 — Gate objects, not booleans

Quality decisions are modeled as a list of `CaptureGate` (typed, with critical/warning severity), not scattered booleans. `passed` = all critical gates pass; warnings are surfaced separately. Add new checks as new gates, sorted critical-first.
