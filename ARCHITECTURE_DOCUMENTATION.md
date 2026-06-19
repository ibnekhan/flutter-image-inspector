# Architecture Documentation

_Last reconciled: 06/19/2026 — reflects commit `9c112df` (guided capture module)._

## 1. The central seam: package vs. example

The whole repo is organized around one boundary:

| | `lib/` (the package) | `example/` (the app) |
|---|---|---|
| Purpose | Reusable, publishable analysis engine | Runnable "Ingredient Inspector" demo |
| Allowed deps | `image`, `google_mlkit_text_recognition` | UI, `provider`, `camera`, `image_picker`, `permission_handler`, `path_provider` + the package (path dep) |
| Owns | Pixel math, scoring, OCR | UI, state, navigation, permissions, camera, the guided-capture pipeline |
| Tested | 21 model unit tests | none yet |

The example depends on the package via `flutter_image_inspector: { path: ../ }` ([example/pubspec.yaml](example/pubspec.yaml)). **Rule of thumb:** anything reusable and platform-neutral belongs in `lib/`; anything about *this app* (state, camera, permissions, UX) belongs in `example/`. Consumers of the package bring their own UI/state — exactly as the example does.

## 2. Module taxonomy (the project's own — not a `lib/features/` convention)

| Module | Path | Role | Doc |
|---|---|---|---|
| **Package core** | `lib/src/{models,services}/` | Analysis engine | [PACKAGE_CORE_DOCUMENTATION.md](PACKAGE_CORE_DOCUMENTATION.md) |
| **App shell** | `example/lib/main.dart`, `example/lib/screens/home_screen.dart` | Boot + landing | this doc, §5 |
| **App services** | `example/lib/services/` | `image_picker` + permission wrappers | this doc, §5 |
| **Capture** | `example/lib/capture/{models,pipeline,providers,screens}/` | Guided ingredient/product capture (16 files) | [CAPTURE_MODULE_DOCUMENTATION.md](CAPTURE_MODULE_DOCUMENTATION.md) |

## 3. Layering & design patterns

- **Package** — single-service, **config-driven pipeline**. No DI framework, no state management. Callers own the `ImageAnalysisService` lifetime and must call `dispose()`. The API is effectively a pure async function: `analyzeImage(...) → AnalysisResult`.
- **Example** — layered: **UI (screens) → state (provider) → pipeline (pure processing) → package**. The `capture/pipeline/` layer is deliberately separate from UI and state; each stage is a small near-stateless component, orchestrated by `LabelCaptureValidator`.

## 4. State management

`provider` (`^6.1.2`), used in exactly **one** place and **scoped**, not global:

- `main.dart` has **no** root-level `Provider`/`MultiProvider` ([example/lib/main.dart](example/lib/main.dart)). It's a plain `MaterialApp` (`title: 'Ingredient Inspector'`, Material 3, `home: HomeScreen`).
- `CaptureSessionScreen` creates a `ChangeNotifierProvider<CaptureSessionProvider>` inline ([example/lib/capture/screens/capture_session_screen.dart:21](example/lib/capture/screens/capture_session_screen.dart:21)), scoping session state to that subtree's lifetime.

`CaptureSessionProvider` ([example/lib/capture/providers/capture_session_provider.dart:11](example/lib/capture/providers/capture_session_provider.dart:11)) is a `ChangeNotifier` with flat mutable state: `List<ProductCaptureResult> products`, `IngredientCaptureResult? ingredients`, `bool _isProcessing`, `String? _error`. It owns a `LabelCaptureValidator` and disposes it. Constraints: `minProducts=2`, `maxProducts=3`; `canSubmit = products.length >= 2 && ingredients != null`. Every mutation flows through a private `_run()` that toggles `_isProcessing`, wraps the action in `try/catch`, sets `_error`, and always `notifyListeners()` in `finally`.

> The old `image_analysis_provider.dart` referenced in pre-reconcile docs **no longer exists**.

## 5. App shell & services

- **`main.dart`** — bootstrap only; `runApp(const MyApp())`.
- **`HomeScreen`** ([example/lib/screens/home_screen.dart](example/lib/screens/home_screen.dart)) — stateless landing page, single `FilledButton.icon` ("Scan Product & Ingredients") → `Navigator.push` to `CaptureSessionScreen`. No state, no package calls.
- **`ImagePickerService`** ([example/lib/services/image_picker_service.dart](example/lib/services/image_picker_service.dart)) — wraps `image_picker`; `pickImageFromGallery()` / `captureImageFromCamera()` → `Future<File?>` at `imageQuality: 100`.
- **`PermissionService`** ([example/lib/services/permission_service.dart](example/lib/services/permission_service.dart)) — wraps `permission_handler`; camera + photo-library request/status helpers; uses `Permission.photos` (Android 13+ media). Errors swallowed → safe defaults.

Both services are defined in the shell but **consumed by the capture module**, not by the shell screens.

## 6. Navigation

Entirely **imperative** `Navigator.push` / `MaterialPageRoute` — no named routes, no `go_router`.

```
HomeScreen
  └─► CaptureSessionScreen            (scoped ChangeNotifierProvider here)
        ├─► GuidedCameraScreen(product)     → returns File via Navigator.pop
        ├─► GuidedCameraScreen(ingredients) → returns File via Navigator.pop
        └─► IngredientResultScreen(result)
```

`GuidedCameraScreen` pops a `File?` back to `CaptureSessionScreen`, which calls the provider's `addProduct()` / `setIngredients()`.

## 7. Data flow

Two entry paths converge on `LabelCaptureValidator`:

**Gallery / OS-camera path**
`ImagePickerService.pick…()` → `File` → `CaptureSessionProvider.addProduct/setIngredients` → `LabelCaptureValidator.validate/validateProduct` → result model → `notifyListeners()`.

**Live guided-camera path**
`CameraController.startImageStream` → `CameraFrameAnalyzer.analyze(CameraImage)` → `LiveGateResult` → 4-consecutive-good-frame streak → `takePicture()` → `File` popped → same validator path.

**Inside `LabelCaptureValidator`** ([example/lib/capture/pipeline/label_capture_validator.dart:21](example/lib/capture/pipeline/label_capture_validator.dart:21)):
1. `OrientationNormalizer.normalize` → baked-EXIF JPEG on disk + decoded `img.Image`.
2. `ImageAnalysisService.analyzeImage` (package; blur + quality + readability, `enableOCR: false`).
3. `OcrTextService.recognize` → `OcrOutcome` (text + boxes + lines).
4. `CutoffDetector.detect` + `ingredientRegion` (union of text boxes).
5. `RegionSharpness.blurInRegion` / `centerWeightedBlur`.
6. `GlareDetector.analyze` (over the text region only).
7. `ReadabilityScorer.score` (OCR-aware blend).
8. `_buildGates` → `List<CaptureGate>` (3 critical: textPresent, sharp, notCutOff; 3 warnings: noGlare, readable, legibleSize).
9. Returns `IngredientCaptureResult` (embeds the package's `AnalysisResult`).

## 8. Cross-cutting conventions

- **Resource ownership is explicit**: `ImageAnalysisService`, `OcrTextService`, `CameraController`, and `LabelCaptureValidator` all expose `dispose()`; owners call it (provider disposes the validator; `GuidedCameraScreen` disposes the controller via `WidgetsBindingObserver`).
- **EXIF normalization is mandatory** before pixel analysis — see §7 step 1 and the capture doc.
- **Logging** is `kDebugMode`-gated in the *package*; the example services currently log unconditionally (flagged in [CODING_STANDARDS.md](CODING_STANDARDS.md)).
