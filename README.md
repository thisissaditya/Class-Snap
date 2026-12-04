# Class Snap

**Offline-first lecture slide vault, voice-context recorder, and grounded on-device RAG study assistant for college students** — zero shared backend cost, zero pre-seeded dummy clutter, and downloadable directly as a self-contained Android APK or runnable in Chrome Web view.

<p align="center">
  <a href="https://github.com/thisissaditya/Class-Snap/releases/latest">
    <img src="https://img.shields.io/badge/Download-Android%20APK-6366F1?style=for-the-badge&logo=android&logoColor=white" alt="Download Android APK" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.x%20%7C%20Web%20%2B%20Android-06B6D4?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Android and Web" />
  <img src="https://img.shields.io/badge/Storage-SQLite%20%2B%20FTS5-10B981?style=for-the-badge" alt="SQLite FTS5" />
  <img src="https://img.shields.io/badge/AI-Local%20RAG%20%2B%20BYOK-F59E0B?style=for-the-badge" alt="Local RAG and BYOK" />
</p>

---

## Screenshots

### Bento Study Dashboard — Dark Midnight & Daylight Light Modes
| Deep Midnight Bento (Desktop & Tablet) | Daylight Light Mode |
| :---: | :---: |
| ![Class Snap Dark Dashboard](docs/screenshots/dashboard-dark.png) | ![Class Snap Light Dashboard](docs/screenshots/dashboard-light.png) |

### On-Device Grounded RAG Assistant & Offline Portability
| Ask Notes (Grounded Citations + No-Answer Gate) | Notes-to-PDF, Hardened `.zip` Vault & App Updates |
| :---: | :---: |
| ![Class Snap Notes Assistant](docs/screenshots/notes-assistant.png) | ![Class Snap Portability & Backup](docs/screenshots/portability-backup.png) |

---

## Download & Install (Android APK)

1. Open [**GitHub Releases (Latest)**](https://github.com/thisissaditya/Class-Snap/releases/latest).
2. Download `Class-Snap-v1.0.0.apk` (and optionally verify integrity using the attached `.sha256` checksum).
3. Allow **Install unknown apps** for your browser/file manager on Android (Android 6.0+ / `minSdk 23`) and install.
4. Class Snap starts with a **100% clean empty vault** — create your first subject or restore an existing `.zip` vault backup immediately.

> [!NOTE]
> **Built-In In-App Updates (`AppUpdateService`):** Class Snap periodically checks `api.github.com/repos/thisissaditya/Class-Snap/releases/latest` (opt-out toggleable under **App Updates**), sends zero personal/device data, and redirects safely to verified GitHub Release/APK links whenever a new version, feature module, or billing update ships — never crashing when offline.

---

## Core Workflow

1. **Clean Vault Start & Subject Organization (`DashboardScreen`)**
   - Starts completely empty (no fake dummy subjects or sample slides on either Android or Web).
   - Organize lectures into color-coded Bento subject folders with live mastery rings and responsive Desktop Navigation Rail (`>= 780px`) or Mobile Frosted Glass Dock (`< 780px`).
2. **Photo-Only Direct Capture + Burst Mode + Import (`CameraScreen`)**
   - Toggle **SINGLE** vs **BURST 3×** rapid capture straight into app-private `app_vault/` storage (zero system gallery pollution), or import slide images directly on Web and Android.
   - Auto-selects the current class folder via the **Weekly Timetable Auto-Matcher** (`TimetableScreen`).
3. **5-Minute Study Voice Notes (`VoiceAudioService` + `VoiceNoteBar`)**
   - Record up to 5 minutes explaining what the professor emphasized: AAC (`.m4a`) on Android and Opus/WAV browser blobs on Chrome Web.
   - Play back with pause/resume position preservation and one-tap **Voice** indicator directly inside `SlideViewerScreen` and `RevisionModeScreen`.
4. **Sequence, OCR & Active-Recall Revision (`FolderDetailScreen` + `RevisionModeScreen`)**
   - Drag-and-drop slides into your exam study order inside atomic SQLite transactions.
   - Background ML Kit text recognition (`OcrQueueService`) indexes slide text into SQLite `fts_slides` for instant prefix search (`VaultSearchScreen`).
   - Practice active-recall flashcards (`Pending`, `Revise Again`, `Mastered`) with an optional high-contrast clarity filter.
5. **Grounded Notes Assistant (`NotesAssistantScreen`)**
   - Add private text notes or parse text-searchable lecture PDFs (`PdfParserService`), then ask subject-scoped questions.
   - Retrieves top passages locally with BM25 scoring (`RagEngine`), displays verifiable passage citations, rejects unsupported questions with a deterministic **No-Answer Gate**, and optionally synthesizes answers using your own **BYOK** key (Gemini, Groq, or local Ollama).
6. **Offline Portability (`PortabilitySheet`)**
   - **1-Tap Notes & Slides-to-PDF (`PdfExportService`):** Export any subject's ordered slide sequence, images, study notes, OCR text, and attached documents into an offline `.pdf` study packet.
   - **Hardened Vault Backup & Restore (`ZipBackupService`):** Export all SQLite tables and `app_vault/` media into a portable `.zip` archive (Android Keystore secrets strictly excluded), and restore cleanly on Android or Web sessions.

---

## Architecture (₹0 Backend, Local-First)

| Layer | Implementation | Responsibility |
|---|---|---|
| **Database & FTS5** | `sqflite` v2 + SQLite FTS5 (`DbHelper`) | App-private `class_snap.db` storing subjects, timetable, slides, notes, RAG chunks, and chat history with atomic transactions. |
| **Private Media Vault** | `app_vault/` (`LocalFileService`) + `VoiceAudioService` | Traversal-guarded storage (`subjects/sub_{id}/slides` & `audio`) plus Web session `blob:`/`data:` support. |
| **On-Device OCR & Search** | `google_mlkit_text_recognition` (`OcrQueueService`) | Sequential background OCR indexing into `fts_slides` for instant offline prefix search. |
| **Local RAG Engine** | Pure-Dart BM25 + overlapping chunker (`RagEngine`) | Strictly subject-scoped passage retrieval across notes, PDFs, and slide OCR/notes with deterministic No-Answer Gate. |
| **Optional BYOK AI** | `flutter_secure_storage` + `ByokAiService` | User-supplied Gemini (`x-goog-api-key` header), Groq, or SSRF-guarded local Ollama inference. |
| **Portability** | `syncfusion_flutter_pdf` + `archive` | Multi-page subject PDF generation (`PdfExportService`) and Zip-Slip/Zip-Bomb-safe `.zip` export/restore (`ZipBackupService`). |
| **Release & Update Pipeline** | `AppUpdateService` + GitHub Actions | Semver release checking with HTTPS domain pinning + APK CI workflow template (`docs/ci/release-apk.yml`). |

---

## Security & Privacy Guarantees

- **Zero Hardcoded Secrets & Zero Analytics:** All user notes, photos, and voice recordings stay strictly on-device. No analytics SDKs, crash trackers, or third-party cloud databases exist in the codebase.
- **Android OS Hardening:** [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml) sets `android:allowBackup="false"` and [network_security_config.xml](android/app/src/main/res/xml/network_security_config.xml) blocks cleartext HTTP across public hosts while allowing loopback-only (`localhost`, `127.0.0.1`, `10.0.2.2`) local Ollama.
- **BYOK Isolation & SSRF Defenses:** API keys live strictly in Android Keystore via `flutter_secure_storage` and are never included in `.zip` backups (`includesByokSecrets: false`). `ByokAiService.validateOllamaUri` restricts cleartext `http://` to loopback / RFC1918 LAN IPs, Gemini keys travel strictly in the `x-goog-api-key` header, and XML prompt delimiters are escaped against injection.
- **Hardened PDF Ingestion:** `PdfParserService` verifies `%PDF-` magic bytes, caps input at 10 MB and 250 pages, and strips NUL/control bytes before indexing.
- **Hardened `.zip` Vault Restore (`ZipBackupService`):**
  - Blocks **Zip-Slip** attacks (rejects `..`, `\`, drive prefixes, absolute paths, NUL/control bytes, and symbolic/hard links).
  - Enforces **Zip-Bomb** ceilings (150 MB input cap, 5,000 max entries, 50 MB per file, 250 MB running decompressed ceiling verified against actual decompressed byte counts).
  - Validates `manifest.json`, `database.json` schemas, and foreign-key integrity before staging `app_vault/` files and executing an atomic SQLite replacement transaction with directory rollback.
- **Supply-Chain Verified In-App Updates:** `AppUpdateService.isAllowedReleaseUri` restricts update downloads exclusively to `https://github.com/thisissaditya/Class-Snap/` and official GitHub release asset CDN hosts (`objects.githubusercontent.com`, `release-assets.githubusercontent.com`).

---

## Quick Start & Local Development

### Prerequisites
- Flutter SDK (`>=3.4.0 <4.0.0` Dart SDK; local SDK folder `./flutter/` supported)
- Chrome (for Web view) or Android SDK (`minSdk 23`) / Java 17

### Run Static Analysis & Automated Tests
```bash
git clone https://github.com/thisissaditya/Class-Snap.git
cd Class-Snap
flutter pub get
flutter analyze
flutter test
```

### Run Web View Locally
```powershell
# Windows PowerShell (with bundled SDK):
.\flutter\bin\flutter.bat run -d chrome --web-port 8080

# Standard PATH:
flutter run -d chrome --web-port 8080
```

### Build Release APK & Publish Updates
- Push locally via Android SDK:
  ```bash
  flutter build apk --release
  ```
- **Automated GitHub Releases (Zero Local Android SDK Needed):** Copy [docs/ci/release-apk.yml](docs/ci/release-apk.yml) into `.github/workflows/release-apk.yml` on GitHub (or run `gh auth refresh -s workflow` before pushing), then tag & push `v1.0.0` (`git tag v1.0.0 && git push origin v1.0.0`). GitHub Actions automatically runs `flutter analyze`, `flutter test`, builds `Class-Snap-<tag>.apk` + `.sha256`, and publishes the APK directly to GitHub Releases. Existing user installs will be notified cleanly in-app via `AppUpdateService`.
- Future release notes can optionally include `<!-- class_snap_meta:{"min_version":"1.1.0","required":false,"billing_available":true} -->` to trigger structured upgrade prompts safely without breaking older versions.

---

## Project Structure

```text
docs/
├── ci/release-apk.yml                     # GitHub Actions CI template: analyze, test, build & publish Android APK
└── screenshots/                           # Showcase PNG screenshots (Dark, Light, Assistant, Portability)
lib/
├── app.dart                               # GoRouter scale-slide navigation & 340ms AnimatedTheme morph
├── main.dart                              # App entrypoint & orientation setup
├── core/
│   ├── database/
│   │   ├── db_helper.dart                 # SQLite v2 + FTS5 triggers & atomic backup export/restore transactions
│   │   └── models/                        # Subject, SlideItem, NoteItem, NoteChunk, ChatMessage, TimetableSlot
│   ├── media/voice_audio_service.dart     # Cross-platform 5-min mic recording (Android .m4a + Web Opus/WAV)
│   ├── storage/local_file_service.dart    # App-private app_vault/ manager with path-traversal protection
│   ├── updates/
│   │   ├── app_update_service.dart        # Semver GitHub Release checker, metadata parser & URL allowlist
│   │   └── app_update_sheet.dart          # Non-crashing in-app update dialog & APK download redirect
│   ├── widgets/vault_slide_image.dart     # Shared renderer for app_vault files, Web blobs & data URIs
│   └── theme/                             # Deep Midnight Dark & Daylight Light tokens, BentoGlowCard & motion
└── features/
    ├── dashboard/                         # Clean empty-vault start, Desktop Rail, Hero Bento & Frosted Glass Dock
    ├── camera/                            # Photo-only camera (Single & 3x Burst), device photo import & 5-min mic
    ├── folder_detail/                     # Drag-to-reorder sequence, status filters & 1-Tap PDF export
    ├── portability/
    │   ├── services/
    │   │   ├── pdf_export_service.dart    # Offline notes & slides-to-PDF study packet generator
    │   │   └── zip_backup_service.dart    # Hardened .zip backup & Zip-Slip/Zip-Bomb atomic restore
    │   └── widgets/portability_sheet.dart # Bento modal sheet for PDF export, ZIP backup/restore & app updates
    ├── slide_viewer/                      # Pinch-zoom PhotoViewGallery, clarity filter & audible VoiceNoteBar
    ├── ocr/services/ocr_queue_service.dart # Background ML Kit OCR queue into SQLite FTS5
    ├── search/vault_search_screen.dart    # Instant offline FTS5 search across topics, OCR & notes
    ├── timetable/                         # Weekly schedule CRUD & live Auto-Folder Matcher
    ├── revision/revision_mode_screen.dart # Active-recall Exam Revision Mode with voice memos & clarity filter
    └── assistant/                         # Grounded On-Device RAG chat, PDF parser & encrypted BYOK settings
test/
├── rag_engine_test.dart                   # Chunking, subject scoping, No-Answer, SSRF, path isolation & Timetable
├── portability_test.dart                  # PDF round-trip, Zip-Slip/Zip-Bomb/blob checks, AppUpdateService & UI tests
└── widget_test.dart                       # Mobile/Desktop shells, Folder, Assistant, Timetable, Revision & Search tests
```

---

## Roadmap

- **Phase 1 — Core Vault (Complete):** Bento Subject Dashboard, Photo-Only Direct Camera, 5-Min Study Voice Notes, Subject Picker, Drag-to-Reorder Study Sequences, Pinch-Zoom Slide Viewer.
- **Phase 2 — Campus Notes Assistant, UI Overhaul & Smarts (Complete):** Adaptive Desktop Navigation Rail, Asymmetric Hero Bento, Frosted Glass Dock, Private Text-Note Library, On-Device BM25 RAG + No-Answer Gate, Page-Aware PDF Text Parsing, Encrypted BYOK AI, Background ML Kit OCR into FTS5, Weekly Timetable Auto-Matcher & Exam Revision Mode.
- **Phase 3 — Portability, Audio/Web Parity & Release Readiness (Complete):**
  - [x] 1-Tap Subject Notes & Slides-to-PDF Export (`PdfExportService`)
  - [x] Burst Capture Mode (`BURST 3×`) + Cross-Platform Image Import
  - [x] Real Cross-Platform Voice Recording & Audible Playback (`VoiceAudioService` + `VoiceNoteBar`)
  - [x] Hardened Local Vault ZIP Backup & Atomic Restore (`ZipBackupService` with Web `blob:`/`data:` parity, Zip-Slip & Zip-Bomb guards)
  - [x] Zero-Dummy-Data Clean Vault Production Build, Automated GitHub APK Release Pipeline & In-App Update System (`AppUpdateService`)

---

## License

Built for students, by [@thisissaditya](https://github.com/thisissaditya).
