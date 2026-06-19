# Coding Standards — `flutter_image_inspector`

_Tier: **Security-only** (OWASP-Mobile). No HIPAA section — see §0._
_Last updated: 06/19/2026._

## 0. PHI / HIPAA determination — does NOT apply

This package and example handle **image-quality signals + OCR text of food/supplement product labels** (publicly printed packaging information). No patient identifiers, no diagnosis/medication/prescription fields, no health SDK (`health`/HealthKit/Health Connect), and zero PHI-adjacent terms in `lib/` or `example/lib/capture/`. The data models (`IngredientCaptureResult`, `ProductCaptureResult`, `LiveGateResult`, `CaptureGate`) carry only blur scores, OCR text, bounding-box geometry, and pass/fail booleans.

**Caveat:** if a *downstream* application links captured label text to an identified user's health record, HIPAA obligations fall on that application — not on this package. Re-evaluate this determination if a model in this repo ever gains a user/patient identifier or a health field.

---

## 1. Existing conventions (derived from the codebase — keep imitating)

- **Files:** snake_case. Suffixes carry meaning: `_screen.dart`, `_provider.dart`, `_service.dart`, and pipeline helpers by noun (`_detector.dart`, `_scorer.dart`, `_normalizer.dart`, `_validator.dart`, `_analyzer.dart`).
- **Classes:** UpperCamelCase; named factories use dot-notation (`AnalysisConfig.all()`, `AnalysisConfig.none()`).
- **Privacy:** single leading underscore for all private fields/methods and private widget State classes (`_GuidedCameraScreenState`).
- **Enums:** UpperCamelCase type, lowerCamelCase values (`CaptureMode { product, ingredients }`).
- **Constants:** `static const` lowerCamelCase (`_maxBlurScore`, `_analyzeInterval`).
- **Errors:** `ArgumentError` for invalid input; generic `Exception` for runtime failures (missing file, decode failure). Wrap temp-file lifecycles in `try/finally` (delete in `finally`). Provider actions wrap async work in `try/catch`, set `_error`, and `notifyListeners()` in `finally`.
- **Logging:** in the **package**, gate everything behind `kDebugMode` via `_debugLog` (wraps `dart:developer`); never bare `print` (`avoid_print` is enforced).
- **Lint:** `flutter_lints` + `prefer_const_constructors`, `prefer_const_literals_to_create_immutables`, `avoid_print`, `prefer_single_quotes` ([analysis_options.yaml](analysis_options.yaml)).
- **Resource ownership:** anything holding a native handle (`TextRecognizer`, `CameraController`, validators) exposes `dispose()`; the owner calls it.

---

## 2. Security standards (OWASP-Mobile, this stack)

1. **No secrets in the repo or in VCS metadata.** No API keys, `.env`, `google-services.json`, or `GoogleService-Info.plist` in tracked files. **Credentials never belong in a git remote URL** — use SSH or a credential helper. (See Finding 1.)
2. **Gate all logging behind `kDebugMode`** — including the example's services. `developer.log` can surface in release builds; never log file paths, OCR content, or permission states unconditionally. (M9: Reverse Engineering / information leakage.)
3. **Least-privilege permissions.** Bound legacy Android storage permissions with `android:maxSdkVersion`; don't request `WRITE_EXTERNAL_STORAGE` for a read-only analysis flow. Declare every iOS usage-description key you might trigger. (M1: Improper Platform Usage.)
4. **Temp files:** write to sandboxed storage, set `flush: true`, and delete in `finally`. Surface (don't silently swallow) cleanup failures in release builds so leftover decoded-image files are observable. (M2: Insecure Data Storage.)
5. **On-device only by design.** ML Kit text recognition runs locally; do not add network egress of image bytes or OCR text without an explicit consent + transport-security review (TLS only, no `http://`).
6. **Validate all external input** (file paths, bytes, camera frames) before processing; fail closed with a typed error.

---

## 3. Live findings (06/19/2026 baseline — fix tracker)

| # | Severity | Finding | Anchor | Status |
|---|---|---|---|---|
| 1 | 🔴 **CRITICAL** | Live GitHub PAT (`ghp_…`) in the origin remote URL | `.git/config` (local only; not committed) | **User to revoke + rotate + scrub** (`git remote set-url origin https://github.com/ibnekhan/flutter-image-inspector.git`) |
| 2 | 🟠 Medium | Unguarded `developer.log` leaks file paths/permission states in release | [example/lib/services/image_picker_service.dart:32](example/lib/services/image_picker_service.dart:32), [permission_service.dart](example/lib/services/permission_service.dart) | open |
| 3 | 🟠 Medium | `READ/WRITE_EXTERNAL_STORAGE` without `maxSdkVersion`; `WRITE` unnecessary | [example/android/app/src/main/AndroidManifest.xml:4](example/android/app/src/main/AndroidManifest.xml:4) | open |
| 4 | 🟠 Medium | OCR temp-file cleanup failure swallowed silently in release | [lib/src/services/image_analysis_service.dart:250](lib/src/services/image_analysis_service.dart:250) | open |
| 5 | 🟡 Low | Missing `NSPhotoLibraryAddUsageDescription` (crash if picker saves to library) | [example/ios/Runner/Info.plist](example/ios/Runner/Info.plist) | open |
| 6 | 🟡 Low | OCR text preview (≤100 chars) logged in debug builds | [lib/src/services/image_analysis_service.dart:261](lib/src/services/image_analysis_service.dart:261) | accepted (debug-only, `kDebugMode`-gated) |

**Clean:** no `.env`, no hardcoded keys, no cleartext HTTP, no insecure local storage (SharedPreferences/Hive), no tracked `.DS_Store` or `local.properties`. `.gitignore` coverage verified.

> Finding 1 is the priority. The PAT is not in any commit (confirmed via `git ls-tree`), but it is readable in `.git/config` by any local process/backup. Revoke it at github.com/settings/tokens regardless of scrubbing the URL.
