# Capture Module — Architecture Decision Record

Append-only. Scope: `example/lib/capture/`. Newest at the bottom. Supersede by adding a new linked entry — never edit a past one.

> Seeded 06/19/2026 15:53 PKT from the code added in commit `9c112df` (decisions inferred, not from a contemporaneous log).

---

### ADR-0001 — Re-implement region-scoped scorers instead of reusing the package's whole-image scorers
- **Date:** 06/19/2026 15:53 PKT
- **Context:** The package scores blur/readability/cut-off over the **whole image** and exposes only scalars. For label capture we need scoring scoped to the text region (background bokeh shouldn't fail a sharp label) and access to ML Kit bounding boxes.
- **Decision:** Run OCR directly (`OcrTextService`), compute `ingredientRegion` from text-box union (`CutoffDetector`), and score blur/glare/readability inside that region (`RegionSharpness`, `GlareDetector`, `ReadabilityScorer`). Still call the package's `analyzeImage` for the baseline scores.
- **Consequences:** Two parallel scoring paths exist — don't conflate the capture scorers with the package ones. More ML Kit passes per capture.

### ADR-0002 — Orientation normalization is mandatory before analysis
- **Date:** 06/19/2026 15:53 PKT
- **Context:** The `image` package ignores EXIF rotation; ML Kit `fromFilePath` honours it — so pixel analysis and OCR would see different orientations on rotated phone photos.
- **Decision:** `OrientationNormalizer` bakes EXIF into pixels and re-encodes a temp JPEG (q95); all downstream stages operate on the normalized image. ([orientation_normalizer.dart:26](example/lib/capture/pipeline/orientation_normalizer.dart:26))
- **Consequences:** Consistent coordinate space for boxes + pixels; one extra decode/encode per capture.

### ADR-0003 — Scoped `ChangeNotifierProvider`, no root provider tree
- **Date:** 06/19/2026 15:53 PKT
- **Context:** Session state (products + ingredient result) only matters within the capture flow.
- **Decision:** Create the provider at `CaptureSessionScreen`; keep `main.dart` a plain `MaterialApp`.
- **Consequences:** State lifecycle == session lifecycle; the validator is owned + disposed by the provider; no global state leakage.

### ADR-0004 — OCR-aware readability with a confidence-free fallback
- **Date:** 06/19/2026 15:53 PKT
- **Context:** Some iOS ML Kit builds return null line confidence.
- **Decision:** `ReadabilityScorer` uses `confidence*0.45 + lexical*0.20 + amount*0.15 + sharpness*0.20` when confidence exists; otherwise `lexical*0.45 + amount*0.25 + sharpness*0.30`. ([readability_scorer.dart:11](example/lib/capture/pipeline/readability_scorer.dart:11))
- **Consequences:** Stable scores across platforms; the two weight sets must be kept in sync when tuning.

### ADR-0005 — Auto-capture requires a 4-frame "good" streak
- **Date:** 06/19/2026 15:53 PKT
- **Context:** A single good frame is noisy (motion blur, transient glare).
- **Decision:** Live analysis throttled to 300 ms/frame; fire `takePicture()` only after 4 consecutive `readyToCapture` frames. ([guided_camera_screen.dart](example/lib/capture/screens/guided_camera_screen.dart))
- **Consequences:** ~1.2 s of stable framing before capture; fewer bad auto-captures.

### ADR-0006 — Live and still glare thresholds differ deliberately
- **Date:** 06/19/2026 15:53 PKT
- **Context:** Live frames are compressed YUV; still images are decoded RGB. The same threshold would mis-fire.
- **Decision:** Live gate `_maxGlare=0.05` (strict, luma-only). Still `GlareDetector` `maxGlareFraction=0.12` (lenient, neighbour-checked).
- **Consequences:** Intentional asymmetry — don't "unify" them without re-tuning both.

### ADR-0007 — Submission is left as a stub
- **Date:** 06/19/2026 15:53 PKT
- **Context:** Upload/backend is consumer-specific.
- **Decision:** `CaptureSessionScreen._submit` shows a stub dialog; no network code. ([capture_session_screen.dart:148](example/lib/capture/screens/capture_session_screen.dart:148))
- **Consequences:** Clear integration seam; any network egress of images/OCR text must pass the security review in CODING_STANDARDS §2.5.
