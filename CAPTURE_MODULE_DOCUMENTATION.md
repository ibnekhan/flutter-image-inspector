# Capture Module Documentation — `example/lib/capture/`

_The guided ingredient & product capture module (added in commit `9c112df`, Phase 1 complete). This is the example app's dominant feature: 16 files across `models/`, `pipeline/`, `providers/`, `screens/`._

## 1. Responsibility

Guided, **quality-gated** capture of a product submission: **2–3 product photos + one ingredient-label photo**. Two modes ([models/capture_mode.dart:2](example/lib/capture/models/capture_mode.dart:2)):

- **`CaptureMode.product`** — framing guide + manual shutter; sharpness-only gate.
- **`CaptureMode.ingredients`** — live ML Kit stream with five real-time quality gates + auto-capture.

The module re-implements blur/readability/cut-off **scoped to the OCR text region** rather than the whole image, because the package's whole-image scorers penalize intentional bokeh backgrounds and don't expose bounding boxes. Don't confuse these scorers with the package's.

## 2. End-to-end flow

```
CaptureSessionScreen
  → GuidedCameraScreen (or ImagePickerService gallery pick)
      → CameraFrameAnalyzer            [ingredients mode only]
          → LiveGateResult (per-frame verdict)
              → auto-capture when readyToCapture && goodStreak >= 4
  → File returned via Navigator.pop
  → CaptureSessionProvider.addProduct / setIngredients
      → LabelCaptureValidator.validate / validateProduct
          → OrientationNormalizer → NormalizedImage
          → ImageAnalysisService (package; OCR off)
          → OcrTextService → OcrOutcome (text + boxes + lines)
          → CutoffDetector → cutOffEdges + ingredientRegion
          → RegionSharpness.blurInRegion / centerWeightedBlur
          → GlareDetector.analyze (text region only)
          → ReadabilityScorer.score → ReadabilityBreakdown
          → _buildGates → List<CaptureGate>
          → IngredientCaptureResult / ProductCaptureResult
  → IngredientResultScreen (overlay painter + gate list + readability card + text)
```

## 3. Pipeline stages (`pipeline/`)

| Stage | File | What it does |
|---|---|---|
| **OrientationNormalizer** | [orientation_normalizer.dart:26](example/lib/capture/pipeline/orientation_normalizer.dart:26) | Bakes EXIF rotation into pixels (`img.bakeOrientation`), re-encodes to a temp JPEG (q95). **Mandatory** — the `image` package ignores EXIF but ML Kit `fromFilePath` honours it, so without this, pixel analysis and OCR see different orientations. |
| **OcrTextService** | [ocr_text_service.dart:24](example/lib/capture/pipeline/ocr_text_service.dart:24) | Thin ML Kit wrapper run **directly** (not via the package) to expose block-level bounding boxes + per-line confidence (both unavailable from the package's scalar output). Sorts boxes top→bottom, left→right. |
| **CutoffDetector** | [cutoff_detector.dart:11](example/lib/capture/pipeline/cutoff_detector.dart:11) | Box-geometry cutoff (not pixel contrast): a box "touches" an edge within `marginFraction=0.012` of the shorter dimension. Also computes `ingredientRegion` = union of text boxes padded by `padFraction=0.03`, which scopes all later region analysis. |
| **RegionSharpness** | [region_sharpness.dart:16](example/lib/capture/pipeline/region_sharpness.dart:16) | Blur measured **only inside the text region** (falls back to center 60% when no text). Same math as the package's region blur: variance×0.4 + gradient×0.6. |
| **GlareDetector** | [glare_detector.dart:23](example/lib/capture/pipeline/glare_detector.dart:23) | Counts pixels ≥252 luma whose 4 cardinal neighbours are all ≥248 — dual threshold rejects crisp white labels while catching blown highlights. `maxGlareFraction=0.12`, non-critical. Operates on `ingredientRegion`, skipped if no text region. |
| **ReadabilityScorer** | [readability_scorer.dart:11](example/lib/capture/pipeline/readability_scorer.dart:11) | OCR-aware blend. With confidence: `confidence*0.45 + lexical*0.20 + amount*0.15 + sharpness*0.20`. Fallback (no confidence): `lexical*0.45 + amount*0.25 + sharpness*0.30`. `lexical` = fraction of tokens matching word/measurement patterns; `amount` saturates at 150 alphanumeric chars. |
| **LabelCaptureValidator** | [label_capture_validator.dart:21](example/lib/capture/pipeline/label_capture_validator.dart:21) | Orchestrator for still images; shared by all sources. Thresholds: `_maxBlurScore=0.5`, `_minReadability=0.5`, `_minWords=2`, `_minTextHeightFraction=0.012`. Critical gates: textPresent, sharp, notCutOff. Warnings: noGlare, readable, legibleSize. Owns + disposes `ImageAnalysisService` and `OcrTextService`. |
| **CameraFrameAnalyzer** | [camera_frame_analyzer.dart:16](example/lib/capture/pipeline/camera_frame_analyzer.dart:16) | Live-only. Throttled to one analysis / 300 ms. Signals from ML Kit boxes (rotation-invariant); glare from raw luma (Y-plane ≥252 on Android NV21, computed luma ≥252 on iOS BGRA). Thresholds: `_minChars=8`, `_minCoverage=0.05`, `_minConfidence=0.6`, `_maxGlare=0.05`, `_edgeMarginFraction=0.02`. `readyToCapture = hasText && notCutOff && glareOk && fillOk && readable`. |

## 4. Provider state machine — `CaptureSessionProvider`

[providers/capture_session_provider.dart:11](example/lib/capture/providers/capture_session_provider.dart:11) — `ChangeNotifier`, flat mutable state:

| Field | Type | Meaning |
|---|---|---|
| `products` | `List<ProductCaptureResult>` | 0–3 validated product shots |
| `ingredients` | `IngredientCaptureResult?` | single validated ingredient result |
| `_isProcessing` | `bool` | a validation is running |
| `_error` | `String?` | last error |

Constraints: `minProducts=2`, `maxProducts=3`. `canSubmit = products.length >= 2 && ingredients != null`. All mutations route through `_run()`: set `_isProcessing=true` + notify → run action → `try/catch` sets `_error` → `finally` resets + notifies. Disposes its owned `LabelCaptureValidator`.

## 5. Result models (`models/`)

- **`IngredientCaptureResult`** ([models/ingredient_capture_result.dart:89](example/lib/capture/models/ingredient_capture_result.dart:89)) — analysis scores, OCR text + `List<TextBox>` (normalized-image coords), `ingredientRegion: Rect?`, `cutOffEdges: List<String>`, `regionBlur`, `glareFraction`, `ReadabilityBreakdown`, `List<CaptureGate>`. `passed` = all critical gates pass; `hasWarnings` = any warning gate failed; `failedGates` sorts critical first. Also defines `TextBox`, `OcrLine` (nullable `confidence`), `CaptureGate`, `CaptureGateType`, `ReadabilityBreakdown`.
- **`ProductCaptureResult`** ([models/product_capture_result.dart:1](example/lib/capture/models/product_capture_result.dart:1)) — lightweight: `imagePath`, `width`, `height`, `regionBlur`, `sharp` (blur ≤ 0.5).
- **`LiveGateResult`** ([models/live_gate_result.dart](example/lib/capture/models/live_gate_result.dart)) — per-frame verdict from `CameraFrameAnalyzer`.
- **`CaptureMode`** ([models/capture_mode.dart](example/lib/capture/models/capture_mode.dart)) — `{ product, ingredients }`.

## 6. Screens (`screens/`)

- **`CaptureSessionScreen`** ([screens/capture_session_screen.dart:21](example/lib/capture/screens/capture_session_screen.dart:21)) — creates the scoped `ChangeNotifierProvider`; manages the product grid + ingredient slot UI. `_submit` is a **stub dialog** ([:148](example/lib/capture/screens/capture_session_screen.dart:148)) — the upload/API integration point is intentionally left to the consumer.
- **`GuidedCameraScreen`** ([screens/guided_camera_screen.dart](example/lib/capture/screens/guided_camera_screen.dart)) — `CameraController` + live stream → auto-capture (ingredients) or manual shutter (product). Uses `WidgetsBindingObserver` ([:155](example/lib/capture/screens/guided_camera_screen.dart:155)) to dispose the camera on `inactive` and re-init on `resumed`. `CameraFrameAnalyzer` is only instantiated for ingredients mode.
- **`IngredientResultScreen`** ([screens/ingredient_result_screen.dart](example/lib/capture/screens/ingredient_result_screen.dart)) — detail view: overlay painter (text boxes + ingredient region), gate list, readability card, extracted text.

## 7. Edge cases & gotchas

- **Orientation disagreement** — without `OrientationNormalizer`, the `image` package's pixel rect and ML Kit's boxes live in different coordinate spaces on any rotated photo. Always normalize first.
- **Auto-capture debounce** — requires **4 consecutive** `readyToCapture` frames at 300 ms before firing; prevents premature capture on a single good frame.
- **Glare false-positives on white labels** — the dual pixel+neighbour threshold distinguishes specular highlights from legitimately bright labels.
- **iOS confidence nullability** — `OcrLine.confidence` is nullable; some iOS ML Kit builds return null for all lines, triggering `ReadabilityScorer`'s confidence-free weight set.
- **Live vs. still glare thresholds differ on purpose** — live gate `_maxGlare=0.05` (strict, luma-only on compressed YUV) vs. still `GlareDetector` `maxGlareFraction=0.12` (lenient, neighbour-checked on decoded pixels).
- **No backend wiring** — submission is a stub; consumers wire the upload.
- **No tests yet** — the entire capture module is untested. See [CAPTURE_ADR.md](CAPTURE_ADR.md) for the design decisions worth locking down before adding tests.
