# Package Core Documentation — `flutter_image_inspector` (`lib/`)

_The reusable, publishable analysis engine. No UI, no state, no DI. See [CLAUDE.md](CLAUDE.md) §3–§4 for the quick reference; this doc is the deep version with anchors._

## Public surface (barrel: [lib/flutter_image_inspector.dart](lib/flutter_image_inspector.dart))

Exports exactly three symbols ([flutter_image_inspector.dart:24](lib/flutter_image_inspector.dart:24)): `AnalysisResult`, `AnalysisConfig`, `ImageAnalysisService`.

> ⚠️ The barrel doc-comment usage example (`service.analyzeImage(imageBytes)`, ~line 18) is **stale** — the real signature is named-parameter-only. Also the `dangling_library_doc_comments` analyzer info originates here (add `library;` after the doc comment).

## `AnalysisConfig` ([lib/src/models/analysis_config.dart:27](lib/src/models/analysis_config.dart:27))

Immutable value object, four `final bool` flags, three `const` constructors:

| Constructor | blur | quality | readability | OCR |
|---|---|---|---|---|
| `AnalysisConfig()` | ✓ | ✓ | ✓ | ✗ |
| `AnalysisConfig.all()` | ✓ | ✓ | ✓ | ✓ |
| `AnalysisConfig.none()` | ✗ | ✗ | ✗ | ✗ |

## `AnalysisResult` ([lib/src/models/analysis_result.dart:5](lib/src/models/analysis_result.dart:5))

Required: `width`, `height`, `fileSizeMB`. Everything else has a safe default for disabled features: `isBlurry=false`, `blurScore=0.0`, `localizedBlurScores=null`, `qualityScore=0.0`, `readabilityScore=null`, `hasText=false`, `extractedText=null`, `isCutOff=false`, `cutOffEdges=null`.

Computed getters:
- `qualityDescription` ([:65](lib/src/models/analysis_result.dart:65)) — High ≥0.8 / Medium ≥0.6 / Low ≥0.4 / Very Low.
- `blurDescription` ([:72](lib/src/models/analysis_result.dart:72)) — Sharp <0.3 / Slightly Blurry <0.5 / Blurry <0.7 / Very Blurry.
- `mostBlurryRegion` ([:80](lib/src/models/analysis_result.dart:80)) — max-value region key, or null.
- `hasLocalizedBlur` ([:100](lib/src/models/analysis_result.dart:100)) — `(max − min) > 0.3` across region scores.

## `ImageAnalysisService` ([lib/src/services/image_analysis_service.dart](lib/src/services/image_analysis_service.dart))

Two public members:
- `analyzeImage({Uint8List? imageBytes, String? imageFilePath, AnalysisConfig config = const AnalysisConfig()}) → Future<AnalysisResult>` ([:93](lib/src/services/image_analysis_service.dart:93))
- `dispose()` ([:954](lib/src/services/image_analysis_service.dart:954)) — closes the `TextRecognizer`.

`TextRecognizer` is constructed eagerly ([:24](lib/src/services/image_analysis_service.dart:24)) — always created even when OCR never runs. **Always `dispose()`** to release it.

### Pipeline (in order)

1. **Input resolution** ([:101](lib/src/services/image_analysis_service.dart:101)) — reads file bytes if only a path given; `ArgumentError` if neither; `Exception` if the file is missing. With both, **bytes drive pixel analysis, the path drives OCR** — they can diverge if the caller passes mismatched content.
2. **Decode** ([:126](lib/src/services/image_analysis_service.dart:126)) — `img.decodeImage`; `Exception` on null.
3. **Dimensions + `fileSizeMB`** ([:136](lib/src/services/image_analysis_service.dart:136)) — always computed.
4. **Blur** (if `enableBlurDetection`, [:155](lib/src/services/image_analysis_service.dart:155)) — `blurScore = avg*0.5 + maxLocalized*0.5`; `isBlurry = blurScore > 0.2 || maxLocalized > 0.4`.
5. **OCR** (if `enableOCR || enableReadabilityAssessment`, [:197](lib/src/services/image_analysis_service.dart:197)) — file-path or temp-file route; failures swallowed.
6. **Readability + cut-off** (if `enableReadabilityAssessment`, [:268](lib/src/services/image_analysis_service.dart:268)) — `hasLargeText = textWordCount > 5`; cut-off detection always runs here.
7. **Quality** (if `enableQualityAssessment`, [:309](lib/src/services/image_analysis_service.dart:309)) — `blurForQuality=0.0` when blur disabled; 50/50 blend with readability when large text.

### Scoring formulas

- **Blur (per region)** ([:511](lib/src/services/image_analysis_service.dart:511), [:583](lib/src/services/image_analysis_service.dart:583)) — `varianceBlur*0.4 + gradientBlur*0.6`; `varianceBlur = 1 − clamp(variance/100)`, `gradientBlur = 1 − clamp(avgGradient/30)`. Returns `0.5` for an empty region/image.
- **Quality** ([:674](lib/src/services/image_analysis_service.dart:674)) — `adjustedResolution*0.3 + sharpness*0.5 + compression*0.2`; if large text: `baseQuality*0.5 + readability*0.5` ([:683](lib/src/services/image_analysis_service.dart:683)).
- **Readability** ([:769](lib/src/services/image_analysis_service.dart:769)) — `textSharpness*0.6 + textResolution*0.2 + compression*0.2`.
- **Cut-off** ([:782](lib/src/services/image_analysis_service.dart:782)) — 10px edge band; flag when `avgContrast > 45 && contrastCount > 10`. Method 2 (OCR-based) is vestigial/empty.

### Non-obvious behavior (read before relying on results)

| Scenario | What actually happens | Anchor |
|---|---|---|
| `enableReadabilityAssessment=true, enableOCR=false` | OCR runs anyway; `hasText`/`extractedText` get populated despite "OCR off" | [:197](lib/src/services/image_analysis_service.dart:197) |
| `enableReadabilityAssessment=true` | Cut-off detection always runs | [:292](lib/src/services/image_analysis_service.dart:292) |
| `enableQualityAssessment=true, enableBlurDetection=false` | `blurForQuality=0.0` → quality treats image as perfectly sharp | [:312](lib/src/services/image_analysis_service.dart:312) |
| `textWordCount > 5` + readability on | Quality becomes a 50/50 blend with readability — **not comparable** across text/non-text images | [:683](lib/src/services/image_analysis_service.dart:683) |
| OCR-from-bytes | Bytes written to `Directory.systemTemp` (prefix `fii_ocr_`), OCR via `fromFilePath`, temp deleted in `finally` (silently on failure) | [:217](lib/src/services/image_analysis_service.dart:217) |

### OCR-from-bytes workaround (the "why")

ML Kit's `InputImage.fromBytes` expects raw NV21/BGRA pixel data, not encoded JPEG/PNG. The service writes encoded bytes to a temp file and uses `fromFilePath` instead ([:206](lib/src/services/image_analysis_service.dart:206)). The temp dir is removed in `finally`; a delete failure is logged at warning level only (does not propagate). See [GLOBAL_ADR.md](GLOBAL_ADR.md) ADR-0001.

## Testing status

[test/flutter_image_inspector_test.dart](test/flutter_image_inspector_test.dart) — 21 model unit tests (config + result getters/defaults), all passing. The service itself is **not** unit-tested (needs ML Kit channels + real decoding → integration test territory).
