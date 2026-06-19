# Global Architecture Decision Record

Append-only. Newest at the bottom. Each entry: date + time, context, decision, consequences. Supersede by adding a new entry that links back — never edit a past entry.

> Seeded 06/19/2026 15:53 PKT from the existing codebase (decisions inferred from code + docs, not from a contemporaneous log).

---

### ADR-0001 — OCR from bytes uses a temp-file route, not `InputImage.fromBytes`
- **Date:** 06/19/2026 15:53 PKT
- **Context:** ML Kit's `InputImage.fromBytes` expects raw NV21/BGRA pixel data, not encoded JPEG/PNG. Callers pass encoded bytes.
- **Decision:** When only `imageBytes` is provided, write them to `Directory.systemTemp` (prefix `fii_ocr_`), run OCR via `InputImage.fromFilePath`, and delete the temp dir in `finally`. ([lib/src/services/image_analysis_service.dart:206](lib/src/services/image_analysis_service.dart:206))
- **Consequences:** Reliable OCR for encoded images; a brief on-disk copy of the decoded image; cleanup failures are currently swallowed (see CODING_STANDARDS Finding 4 — should be surfaced in release).

### ADR-0002 — Standalone app converted into a publishable package + example
- **Date:** 06/19/2026 15:53 PKT
- **Context:** The repo began as a single app. The reusable analysis logic had value independent of the app shell.
- **Decision:** Split into a pure-Dart package (`lib/`, no UI/state/platform) and a runnable `example/` consuming it via a path dep. No root `android/`/`ios/`.
- **Consequences:** Publishable to pub.dev; consumers bring their own UI/state. `cd ios` at root fails — platform projects live under `example/`. `PACKAGE_CONVERSION_PLAN.md` recorded this migration and is now historical (archivable).

### ADR-0003 — Mobile-only (Android + iOS); no web/desktop
- **Date:** 06/19/2026 15:53 PKT
- **Context:** The core service imports `dart:io`; ML Kit is mobile-only.
- **Decision:** Declare `platforms: android, ios` in `pubspec.yaml`; do not support web/desktop.
- **Consequences:** Clear pub.dev platform badges; no `dart:io` abstraction needed; web consumers are rejected at resolve time.

### ADR-0004 — Flutter pinned via FVM to 3.35.7
- **Date:** 06/19/2026 15:53 PKT
- **Context:** Reproducible builds across machines/IDEs.
- **Decision:** Pin via `.fvmrc` → 3.35.7; always invoke `fvm flutter …`. VS Code wired via `.vscode/settings.json`; Android Studio via `~/fvm/default`.
- **Consequences:** Bare `flutter` may use the wrong SDK. `.fvm/` is gitignored.

### ADR-0005 — Stay on `google_mlkit_text_recognition 0.12.1` for now (defer the iOS-sim fix)
- **Date:** 06/19/2026 15:53 PKT
- **Context:** ML Kit 0.12 pods force the iOS simulator build to x86_64, so arm64-only iOS-26 simulators can't be targeted from the IDE. `0.15.1` is available with arm64-simulator slices.
- **Decision:** Keep 0.12.1; work around via iOS ≤18 sims, a physical device, Android, or the arm64 terminal. Upgrade to 0.15.x is the proper fix but deferred.
- **Consequences:** IDE iOS-26 sim runs blocked until upgrade. See CLAUDE.md §5. _Supersede this entry when the upgrade lands._
