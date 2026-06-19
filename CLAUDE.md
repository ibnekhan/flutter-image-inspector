# CLAUDE.md

Authoritative context for this repository — for AI assistants (Claude Code) and human contributors. It captures what the project is, how the code works, how to run/test/publish it, and the non-obvious gotchas. Keep it updated when behavior changes.

> **Doc index** (the project's AI brain — read these for depth):
> - [ARCHITECTURE_DOCUMENTATION.md](ARCHITECTURE_DOCUMENTATION.md) — layering, the package/example seam, state, navigation, data flow, module taxonomy.
> - [PACKAGE_CORE_DOCUMENTATION.md](PACKAGE_CORE_DOCUMENTATION.md) — the reusable `lib/` analysis engine (public API + pipeline internals).
> - [CAPTURE_MODULE_DOCUMENTATION.md](CAPTURE_MODULE_DOCUMENTATION.md) — the guided ingredient/product capture module in `example/lib/capture/`.
> - [CODING_STANDARDS.md](CODING_STANDARDS.md) — security standards (OWASP-Mobile) + the live security findings for this repo.
> - [CODING_PATTERNS.md](CODING_PATTERNS.md) — concrete idioms to imitate.
> - [GLOBAL_ADR.md](GLOBAL_ADR.md) / [CAPTURE_ADR.md](CAPTURE_ADR.md) — append-only decision logs.

---

## 1. What this is

**`flutter_image_inspector`** is a Flutter **package** (targeting pub.dev) that analyzes images on-device. It provides five capabilities:

1. **Blur detection** — overall blur + localized blur across a 3×3 grid.
2. **Quality assessment** — a 0–1 score from resolution, sharpness, and compression.
3. **Readability assessment** — text-focused score predicting OCR success probability.
4. **Text cut-off detection** — flags edges where text appears clipped.
5. **OCR** — text extraction via Google ML Kit.

The repo was **originally a standalone app** and has been converted into a reusable package. The original app now lives in [`example/`](example/) and consumes the package via a path dependency. The example has since **evolved into a guided "Ingredient Inspector" capture demo** — it scans 2–3 product photos plus one ingredient-label photo through a live, quality-gated capture pipeline (see [CAPTURE_MODULE_DOCUMENTATION.md](CAPTURE_MODULE_DOCUMENTATION.md)). The package itself remains a generic image-analysis engine.

**Package metadata** ([pubspec.yaml](pubspec.yaml)): version `1.0.0`, Dart SDK `>=3.9.0 <4.0.0`, Flutter `>=3.0.0`, `platforms: android, ios`. Repo owner: `github.com/ibnekhan/flutter-image-inspector` (verified to exist/public). License: MIT © ibnekhan.

---

## 2. Repository layout

```
lib/
  flutter_image_inspector.dart          # Public barrel — exports the 3 classes below
  src/
    models/analysis_config.dart         # AnalysisConfig  (feature toggles)
    models/analysis_result.dart         # AnalysisResult  (output data + getters)
    services/image_analysis_service.dart# ImageAnalysisService (~960 lines, all logic)
example/                                 # Runnable demo app (the "Ingredient Inspector")
  lib/main.dart                         # Entry point — plain MaterialApp, home: HomeScreen (NO root Provider)
  lib/screens/home_screen.dart          # Landing screen; CTA → CaptureSessionScreen
  lib/services/                         # image_picker_service.dart, permission_service.dart (app-only)
  lib/capture/                          # Guided ingredient/product capture module (Phase 1)
    models/      capture_mode.dart, live_gate_result.dart,
                 ingredient_capture_result.dart, product_capture_result.dart
    pipeline/    orientation_normalizer.dart, ocr_text_service.dart, cutoff_detector.dart,
                 glare_detector.dart, region_sharpness.dart, readability_scorer.dart,
                 label_capture_validator.dart, camera_frame_analyzer.dart
    providers/   capture_session_provider.dart      # ChangeNotifier, scoped to the session
    screens/     capture_session_screen.dart, guided_camera_screen.dart,
                 ingredient_result_screen.dart
  android/  ios/                        # The platform projects you actually build/run
  pubspec.yaml                          # Depends on flutter_image_inspector: { path: ../ }
test/flutter_image_inspector_test.dart  # 21 unit tests (models)
README.md CHANGELOG.md LICENSE          # pub.dev docs
```

**Key split:** reusable analysis logic lives in the package (`lib/`). App concerns — image picking, permissions, camera, state management (`provider`), and the whole guided-capture flow — live only in `example/`, so consumers bring their own.

> ⚠️ There is **no root `android/`/`ios/`** — this is a pure-Dart package. Platform projects exist only under `example/`. (Running `cd ios` from the repo root fails for this reason; use `cd example`.)

> 📝 **Reconciled 06/19/2026.** Earlier versions of this file listed `example/lib/providers/image_analysis_provider.dart` and `example/lib/screens/analysis_result_screen.dart`. Those were removed when the example pivoted to the capture module (commit `9c112df`); neither file exists today. `PACKAGE_CONVERSION_PLAN.md` is now fully historical (all goals met) and can be archived/deleted.

---

## 3. Public API

Imported via the barrel: `import 'package:flutter_image_inspector/flutter_image_inspector.dart';`

```dart
final service = ImageAnalysisService();
final result = await service.analyzeImage(
  imageFilePath: '/path/to/img.jpg',     // OR imageBytes: Uint8List
  config: const AnalysisConfig(),         // optional; see defaults below
);
service.dispose();                        // closes the ML Kit TextRecognizer
```

- Provide **either** `imageBytes` **or** `imageFilePath` (throws `ArgumentError` if neither). If both, bytes are used for analysis and the file path is used for OCR.
- Decodes once with the `image` package, runs only enabled stages, returns an `AnalysisResult`.

### AnalysisConfig ([analysis_config.dart](lib/src/models/analysis_config.dart))

| Flag | Default |
|------|---------|
| `enableBlurDetection` | `true` |
| `enableQualityAssessment` | `true` |
| `enableReadabilityAssessment` | `true` |
| `enableOCR` | `false` |

Constructors: `AnalysisConfig()` (defaults above), `AnalysisConfig.all()` (all true), `AnalysisConfig.none()` (all false).

**Feature dependencies (important):**
- **Readability runs OCR internally** even when `enableOCR == false` (it needs a word count to detect "large text"). Condition at [image_analysis_service.dart:197](lib/src/services/image_analysis_service.dart:197): `if (config.enableOCR || config.enableReadabilityAssessment)`.
- **Cut-off detection is auto-enabled with readability.**
- **Quality incorporates readability** (50/50 blend) when "large text" (> 5 words) is detected.
- **Quality silently loses the sharpness signal when blur detection is off** — `blurForQuality = 0.0`, so quality treats the image as perfectly sharp.

### AnalysisResult ([analysis_result.dart](lib/src/models/analysis_result.dart))

Fields default to safe values when a feature is disabled: `isBlurry=false`, `blurScore=0.0`, `localizedBlurScores=null`, `qualityScore=0.0`, `readabilityScore=null`, `hasText=false`, `extractedText=null`, `isCutOff=false`, `cutOffEdges=null`. Always present: `width`, `height`, `fileSizeMB`.

Getters:
- `qualityDescription` → `High` (≥0.8) / `Medium` (≥0.6) / `Low` (≥0.4) / `Very Low`.
- `blurDescription` → `Sharp` (<0.3) / `Slightly Blurry` (<0.5) / `Blurry` (<0.7) / `Very Blurry`.
- `mostBlurryRegion` → region name with the highest localized blur (or null).
- `hasLocalizedBlur` → true when `(max − min)` of region scores `> 0.3`.

---

## 4. How the analysis works ([image_analysis_service.dart](lib/src/services/image_analysis_service.dart))

All scores are normalized 0.0–1.0. Image is converted to grayscale (red channel) for the pixel math. Heavy debug logging + per-stage stopwatches run only in `kDebugMode`.

**Pipeline** (`analyzeImage`): resolve bytes → decode → dimensions/file size → blur (if enabled) → OCR (if OCR or readability) → readability + cut-off (if enabled) → quality (if enabled) → assemble result.

### Blur
- **Per-region** (`_calculateLocalizedBlurScore`): 3×3 grid → 9 regions named `topLeft, topCenter, topRight, middleLeft, center, middleRight, bottomLeft, bottomCenter, bottomRight`. Each region (`_calculateRegionBlur`) combines **Laplacian variance** and **average gradient magnitude**: `varianceBlur*0.4 + gradientBlur*0.6`, where `varianceBlur = 1 − clamp(variance/100)` and `gradientBlur = 1 − clamp(avgGradient/30)`.
- **Overall** (`_calculateBlurScore`): same combined method across the whole image (sampled every 2nd pixel for variance). Returns `0.5` (not 0.0) for an empty image.
- **Final** `blurScore = averageBlurScore*0.5 + maxLocalizedBlur*0.5`. `isBlurry = blurScore > 0.2 || maxLocalizedBlur > 0.4`.

### Quality (`_calculateQualityScore`)
`adjustedResolution*0.3 + sharpness*0.5 + compression*0.2`, then blended 50/50 with readability if large text.
- `resolutionScore = clamp((w*h)/(1920*1080))`; `adjustedResolution = resolutionScore*0.7 + sharpnessFactor*0.3` (sharp low-res isn't over-penalized).
- `sharpness = 1 − blurScore`.
- `compression` (`_calculateCompressionQualityScore`): bits-per-pixel relative to megapixels (good ranges: ≥8 MP → 0.3–1.5 bpp; ≥2 MP → 0.5–2.0; else 1.0–3.0). Penalizes over-compression artifacts.

### Readability (`_calculateReadabilityScore`)
`textSharpness*0.6 + textResolution*0.2 + compression*0.2` (text needs more sharpness). `textResolution = resolutionScore*0.6 + sharpnessFactor*0.4`.

### Text cut-off (`_detectCutOff` / `_hasTextLikePatternNearEdge`)
Scans a 10px band along each of the four edges for high-contrast, text-like patterns (`contrastThreshold = 30`). An edge is flagged when `avgContrast > 45` and `contrastCount > 10`. Returns `isCutOff` + `cutOffEdges` (subset of `top/bottom/left/right`). (There is a vestigial OCR-based heuristic here that currently does nothing — its branch body is empty.)

### OCR
Google ML Kit `TextRecognizer` (instantiated at construction, not lazily). Runs when `enableOCR` **or** `enableReadabilityAssessment`.
- With `imageFilePath` → `InputImage.fromFilePath`.
- With only `imageBytes` → **bytes are written to a temp file** (`Directory.systemTemp`, prefix `fii_ocr_`), OCR runs via `fromFilePath`, temp dir deleted in `finally`. (ML Kit's `fromBytes` needs raw NV21/BGRA pixel data, not encoded JPEG/PNG — the temp-file route is the reliable workaround.)
- OCR failures are swallowed (sets `hasText=false`, continues).
- "Large text" = `textWordCount > 5`.

---

## 5. Platform support & the iOS-simulator gotcha

**Mobile only — Android + iOS.** The core service imports `dart:io`, and OCR (ML Kit) is mobile-only. Web/Desktop are **not** supported (declared via `platforms:` in pubspec).

### ⚠️ Google ML Kit + Apple-Silicon iOS simulators (READ THIS before debugging iOS builds)

**Symptom:** running the example on a **modern iOS simulator** (e.g., iPhone 17 / iOS 26) fails with:
> `Unable to find a destination matching the provided destination specifier { id:... }`
> …and the "Available destinations" list shows only **`arch:x86_64`** simulators capped at ~iOS 18.5.

**Cause:** iOS 26 simulators are **arm64-only** (Apple dropped x86_64 slices for new sims). Google ML Kit's iOS pods historically force the simulator build to **x86_64** (their binaries lacked arm64-simulator slices), so an x86_64 build literally cannot target an arm64-only simulator. From a plain **arm64 terminal**, `xcodebuild -showdestinations` against the same `example/ios` workspace lists arm64 iOS 26 sims fine — so the project itself is healthy; the constraint comes from the ML Kit toolchain. (A project without ML Kit — e.g., the sibling `skinsafe` app — never hits this with an otherwise identical FVM/Android-Studio setup.)

**Workarounds (run now):**
- Target a **compatible device**: an **iOS ≤ 18.x simulator** (e.g., iPhone 16 Pro), a **physical iPhone**, or just run on **Android**.
- Or run from the **arm64 terminal**: `cd example && fvm flutter run` (can target the iOS 26 sim).

**Proper fix (to use iOS-26 sims from the IDE):** upgrade `google_mlkit_text_recognition` (0.12 → 0.15.x) so newer GoogleMLKit pods with arm64-simulator slices are pulled, then `pod install` in `example/ios`. (The exact `EXCLUDED_ARCHS = arm64` source in the Pods xcconfig was not finally confirmed — verify there before/after the upgrade.) Note: `google_mlkit_text_recognition 0.15.1` is currently available (see §8 outdated note).

---

## 6. Environment & tooling

- **Flutter is pinned via FVM to 3.35.7** (`.fvmrc`, `.fvm/flutter_sdk` → `~/fvm/versions/3.35.7`). `~/fvm/default` also → 3.35.7.
- **Always invoke Flutter as `fvm flutter …`** (not bare `flutter`) to use the pinned version.
- VS Code is wired to FVM (`.vscode/settings.json` → `dart.flutterSdkPath`). Android Studio resolves its Dart/Flutter SDK via `~/fvm/default` (= 3.35.7), so no extra IDE SDK config is needed.
- `.idea/` and `.fvm/` are **gitignored** (IDE run configs are local-only).

---

## 7. Running the app

The runnable target is **`example/`** (the package has no `main`).

**Android Studio** (open the repo root):
- Run config **"Image Inspector"** → `example/lib/main.dart` lives at `.idea/runConfigurations/Image_Inspector.xml`.
- One config serves both platforms — pick the device in the toolbar dropdown, then ▶ Run. (AS runs it from `example/` automatically via the nearest pubspec.)
- For iOS, prefer a physical device or an iOS ≤ 18.x sim — see §5.

**Terminal:**
```bash
cd example
fvm flutter run                 # pick a device, or add -d <id>
```

The example uses `image_picker` + `camera` + `permission_handler` (`camera ^0.11.0+2` drives the live guided-capture viewfinder). The required permissions are already configured (Android manifest: CAMERA/READ_MEDIA_IMAGES/etc.; iOS `Info.plist`: NSCameraUsageDescription, NSPhotoLibraryUsageDescription). Note: `NSPhotoLibraryAddUsageDescription` is **not** declared — add it if the picker ever saves photos back to the library (see [CODING_STANDARDS.md](CODING_STANDARDS.md)).

---

## 8. Testing

- [test/flutter_image_inspector_test.dart](test/flutter_image_inspector_test.dart) — **21 unit tests** covering `AnalysisConfig` (defaults / `.all()` / `.none()` / overrides) and `AnalysisResult` (all four getters, boundaries, safe defaults). Pure Dart, no platform channels. **Baseline 06/19/2026: 21/21 pass.**
- `ImageAnalysisService` is **not** unit-tested (it needs ML Kit platform channels + real image decoding) — that would be an integration test. The capture module (`example/lib/capture/`) has no tests yet.

```bash
fvm flutter test        # from repo root
fvm flutter analyze     # from repo root (or `cd example && fvm flutter analyze`)
```

Lints ([analysis_options.yaml](analysis_options.yaml)): `flutter_lints` + `prefer_const_constructors`, `prefer_const_literals_to_create_immutables`, `avoid_print`, `prefer_single_quotes`.

**Baseline 06/19/2026:** `fvm flutter analyze` → **1 info** only: `dangling_library_doc_comments` at [lib/flutter_image_inspector.dart:1](lib/flutter_image_inspector.dart:1) (fix: add a `library;` directive after the doc comment). `19 packages have newer versions incompatible with current constraints` (notably `google_mlkit_text_recognition 0.12.1 → 0.15.1` — relevant to §5).

---

## 9. Publishing / pub.dev readiness

The package was cleaned up for publishing. Fixes already applied:

1. Replaced the broken widget test (imported deleted `main.dart`) with real model unit tests.
2. Synced README to the actual API (default config, readability/cut-off feature, weights).
3. Added `CHANGELOG.md` (1.0.0) and `LICENSE` (MIT © ibnekhan).
4. Fixed OCR-from-bytes (temp-file route) and removed the unused `flutter/services.dart` import.
5. Removed leftover root app scaffolding (`android/`, `ios/`, `.iml`); set `.metadata` → `project_type: package`.
6. Documented mobile-only support + declared `platforms: android, ios`.
7. Removed redundant `publish_to`.
8. Verified the repo owner URLs.

**Remaining before publishing:**
- One `flutter analyze` info remains: `dangling_library_doc_comments` in [lib/flutter_image_inspector.dart:1](lib/flutter_image_inspector.dart:1) — add a `library;` directive after the doc comment to reach zero issues.
- Run `fvm flutter pub publish --dry-run` and resolve anything it flags.
- Optional: delete the stale root `build/` directory (gitignored leftover).
- The barrel's doc-comment usage example (`service.analyzeImage(imageBytes)`) is stale — the real signature is named-parameter only.

> Note: only the **package** (`lib/`) publishes to pub.dev. The `example/` app and its capture module are not published.

---

## 10. Command reference

```bash
fvm flutter pub get                       # resolve deps (also resolves example/)
fvm flutter analyze                       # static analysis
fvm flutter test                          # run unit tests
cd example && fvm flutter run             # run the demo app
fvm flutter pub publish --dry-run         # validate publish readiness
fvm flutter devices                       # list connected devices/sims
fvm flutter emulators                     # list emulators; --launch <id> to boot
```

---

## 11. Gotchas summary

- **`cd ios` at root fails** — platform projects are under `example/`, not root (pure-Dart package).
- **iOS 26 simulators won't run from the IDE** due to ML Kit forcing x86_64 — see §5.
- **OCR effectively requires a file path or the temp-file route** — raw-bytes `fromBytes` with ML Kit is unreliable for JPEG/PNG.
- **Readability silently runs OCR** even with `enableOCR=false`; disabling OCR does not mean ML Kit is skipped unless readability is also off.
- **Quality score changes meaning when large text is present** (it blends in readability) — don't compare quality scores across text/non-text images naively.
- **Quality treats the image as perfectly sharp when blur detection is off** (`blurForQuality=0.0`).
- **Use `fvm flutter`, never bare `flutter`** — keeps everyone on 3.35.7.
- **`.idea/` is gitignored** — run configs here are per-machine, not shared via git.
- **The capture module re-implements blur/readability/cut-off** scoped to the OCR text region (not whole-image) — see [CAPTURE_MODULE_DOCUMENTATION.md](CAPTURE_MODULE_DOCUMENTATION.md); don't confuse its scorers with the package's.
- **Orientation must be normalized before pixel analysis** — the `image` package ignores EXIF but ML Kit honours it; the capture module bakes EXIF first (`orientation_normalizer.dart`).
- **Security:** a GitHub PAT was found in `.git/config` (local only). Revoke + rotate — see [CODING_STANDARDS.md](CODING_STANDARDS.md) §Findings.
