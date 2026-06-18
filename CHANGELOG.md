# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## 1.0.0 - 2026-06-17

### Added

- Initial release of `flutter_image_inspector`.
- **Blur detection**: overall blur scoring (Laplacian variance + gradient
  magnitude) and localized blur across a 3x3 region grid. The overall score
  combines the whole-image average with the most blurry region.
- **Quality assessment**: 0.0–1.0 score derived from resolution, sharpness, and
  bits-per-pixel compression, blended with readability when a significant amount
  of text is detected.
- **Readability assessment**: text-focused score predicting OCR success
  probability (sharpness-weighted).
- **Text cut-off detection**: flags edges (`top`, `bottom`, `left`, `right`)
  where text appears clipped at the image boundary.
- **OCR text recognition** via Google ML Kit.
- Configurable analysis via `AnalysisConfig` (default, `AnalysisConfig.all()`,
  and `AnalysisConfig.none()`).
- Accepts either `imageBytes` or `imageFilePath` as input.
- Example app demonstrating all features.
