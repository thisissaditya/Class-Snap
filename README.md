# Class Snap

An offline-first lecture slide vault and on-device RAG study assistant for college students — zero cloud lock-in, zero backend cost, and zero digital footprint by default.

Class Snap turns messy phone galleries into subject-scoped study sequences: snap slides directly into an app-private vault, attach 5-minute study voice notes, reorder topics for exam prep, and ask grounded questions over your own captured slide notes, text notes, and PDFs with verifiable passage citations.

---

## The Core Workflow

1. **Snap & Tag (`CameraScreen`)** — Open directly to a photo-only viewfinder (no video mode). Capture slides straight into app-private `app_vault/` storage so lecture photos never pollute your personal gallery.
2. **Attach Voice Context (`VoiceNoteBar`)** — Record up to 5 minutes of AAC audio explaining *how* to study a slide or what the professor emphasized.
3. **Sequence for Study (`FolderDetailScreen`)** — Drag-and-drop slides into your custom exam study order, persisted via atomic SQLite batch transactions, and track revision status (`Pending`, `Revise Again`, `Mastered`).
4. **Ask Your Notes (`NotesAssistantScreen`)** — Add/edit private text notes or import lecture PDFs, then ask questions scoped strictly to that subject (searching across text notes, PDFs, and Phase 1 captured slide annotations). Inspect exact supporting passages, or get a deterministic **"Not found in your notes"** response when your material doesn't cover the topic.

---

## Design & Architecture (₹0, Offline-First)

Most student AI apps rely on a shared cloud database and embedded API keys, which hit free-tier storage caps, leak keys in decompiled APKs, and expose private notes. Class Snap eliminates the shared backend entirely and pairs it with a Deep Midnight Bento + Frosted Glass UI:

| Layer | Implementation | Why |
|---|---|---|
| **Storage & Search** | `sqflite` v2 + SQLite **FTS5** (`class_snap.db`) | Every phone holds its own database — no 512 MB shared ceiling, instant sanitized prefix search via `VaultSearchScreen`. |
| **On-Device OCR** | `google_mlkit_text_recognition` (`OcrQueueService`) | Sequential background OCR indexes captured lecture slides automatically into `fts_slides` and RAG. |
| **Media Vault** | App-private `app_vault/` (`LocalFileService`) | Slides and `.m4a` voice memos stay isolated from the system gallery with path-traversal protection. |
| **On-Device RAG** | Pure-Dart BM25 + overlapping chunker (`RagEngine`) | Searches text notes, PDFs, and slide annotations locally with plural normalization, phrase boosts, and a deterministic No-Answer Gate. |
| **Optional AI (BYOK)** | `flutter_secure_storage` + Gemini / Groq / Ollama | Bring your own free API key (stored in Android Keystore) or point to local Ollama. Works 100% locally even without a key. |
| **Design & Motion** | `BentoGlowCard`, `FrostedGlassPill`, `Hero`, `AnimatedTheme`, `TactileScale` | Desktop Navigation Rail (`>=780px`), Asymmetric Hero Bento spotlight + Mobile frosted dock, hover/focus accessibility, reduced-motion support, and smooth 340ms theme morphs. |
| **State & Routing** | `flutter_riverpod` + `go_router` | Reactive per-subject providers with smooth scale-slide transitions, Weekly Timetable auto-matcher, and Exam Revision Mode. |

---

## Security & Privacy Guarantees

- **Strict Subject-Scoped Retrieval:** Queries filter `subject_id` at both the SQLite query boundary and the in-memory `RagEngine` boundary — notes from one subject never bleed into another.
- **Deterministic No-Answer Gate:** Queries below the relevance threshold (`minRelevanceScore = 0.16`) are rejected locally without invoking an external LLM, preventing hallucinations and saving API quota.
- **App-Private Vault Isolation:** `LocalFileService` canonicalizes paths and rejects `..` traversal or absolute paths outside `app_vault/`.
- **Android OS Hardening:** `android:allowBackup="false"` prevents unencrypted cloud/ADB extraction of local notes/keys, and `network_security_config.xml` blocks external cleartext HTTP while allowing loopback-only local Ollama.
- **Header-Only API Auth:** Gemini BYOK keys are sent strictly in the `x-goog-api-key` HTTP header (never in URL query parameters), preventing secret leakage into HTTP logs.
- **SSRF & Transport Guards:** `ByokAiService.validateOllamaUri` blocks unsafe schemes (`file://`, etc.) and restricts cleartext `http://` strictly to localhost, `10.0.2.2`, and private RFC1918 LAN ranges.
- **Prompt-Injection Boundaries:** Untrusted titles, passages, and queries have XML delimiters (`<`, `>`, `&`, `"`) escaped (`escapeXmlDelimited`) and instructions isolated inside `systemInstruction` / `role: system`.
- **Hardened PDF Ingestion:** Offloaded via `compute()`, verifies `%PDF-` magic bytes, enforces 10 MB / 250-page anti-DoS caps, and strips NUL/control bytes (`PdfParserService`).
- **Encrypted Key Storage:** Optional BYOK API keys live in Android Keystore via `flutter_secure_storage` on mobile (or session memory only on Web preview).

---

## Quick Start

### Prerequisites
- Flutter SDK (`>=3.4.0 <4.0.0` Dart SDK; included locally under `./flutter/` if extracted in workspace)
- Android SDK (for APK builds, `minSdk 23`) or Chrome (for web UI preview)

### Run Locally
```bash
git clone https://github.com/thisissaditya/Class-Snap.git
cd Class-Snap
flutter pub get
```

Run static analysis and unit/widget tests (`15/15` tests covering RAG, OCR/FTS5 search, Timetable auto-match, Exam Revision, security guards & responsive UI):
```bash
flutter analyze
flutter test
```

Launch Web preview (uses in-memory per-subject demo data on Chrome):
```powershell
# Using workspace-local Flutter SDK on Windows PowerShell:
.\flutter\bin\flutter.bat run -d chrome --web-port 8080

# Or if flutter is in PATH:
flutter run -d chrome --web-port 8080
```

Build Android APK:
```bash
flutter build apk --release
```

---

## Project Structure

```text
lib/
├── app.dart                              # GoRouter scale-slide routes & 340ms AnimatedTheme morph
├── main.dart                             # App entrypoint & portrait orientation lock
├── core/
│   ├── database/
│   │   ├── db_helper.dart                # SQLite v2 + FTS5 triggers (slides, notes, chunks, chat)
│   │   └── models/                       # Subject, SlideItem, NoteItem, NoteChunk, ChatMessage
│   ├── storage/local_file_service.dart   # App-private app_vault/ media & audio path manager
│   └── theme/
│       ├── app_colors.dart               # Deep Midnight Dark & Daylight Light tokens
│       ├── bento_surface.dart            # BentoGlowCard (radial glow + rim) & FrostedGlassPill
│       ├── app_states.dart               # BentoSkeletonGrid, BentoListSkeleton & StateFeedbackCard
│       ├── app_motion.dart               # Tactile spring, desktop hover lift, focus & reduced motion
│       ├── app_theme.dart                # Unified Dark/Light SnackBars, Dialogs, Sheets & Tooltips
│       └── app_typography.dart           # Plus Jakarta Sans, Inter & tabular figures
└── features/
    ├── dashboard/                        # Left Navigation Rail (>=780px), Hero Bento & frosted dock
    ├── camera/                           # Photo-only capture overlay, framing grid, AUTO timetable badge & 5-min voice notes
    ├── folder_detail/                    # Drag-to-reorder study list, grid view, status filters
    ├── slide_viewer/                     # Pinch-zoom PhotoViewGallery, clarity contrast boost, status triage & VoiceNoteBar
    ├── ocr/services/ocr_queue_service.dart  # On-device ML Kit background OCR queue into FTS5
    ├── search/vault_search_screen.dart   # Instant offline FTS5 search across topics, OCR & notes
    ├── timetable/                        # Weekly schedule CRUD & live Auto-Folder Matcher
    ├── revision/revision_mode_screen.dart   # Active-recall Exam Revision Mode with voice memos & contrast boost
    └── assistant/
        ├── notes_assistant_screen.dart   # Segmented Ask Notes (RAG) + Notes & PDFs library tabs
        ├── providers/                    # Subject-scoped notes, slide-note bridge, chat, BYOK
        ├── services/
        │   ├── rag_engine.dart           # Chunking, BM25 scorer, plural/phrase boost, No-Answer Gate
        │   ├── pdf_parser_service.dart   # Magic-byte check, 250-page cap, NUL sanitization
        │   └── byok_ai_service.dart      # Encrypted BYOK (Gemini header / Groq / validated Ollama)
        └── widgets/byok_settings_sheet.dart
test/
├── rag_engine_test.dart                  # Chunking, subject scoping, No-Answer, SSRF, path isolation & Timetable
└── widget_test.dart                      # Mobile/Desktop shells, Folder, Assistant, Timetable, Revision & Search UI tests
```

---

## Roadmap

- **Phase 1 — Core Vault (Complete):** Bento Subject Dashboard, Photo-Only Direct Camera, 5-Min Study Voice Notes, Subject Picker, Drag-to-Reorder Study Sequences, Pinch-Zoom Slide Viewer.
- **Phase 2 — Campus Notes Assistant, UI Overhaul & Smarts (Complete):**
  - [x] Adaptive Desktop Navigation Rail, Asymmetric Hero Bento, Frosted Glass Dock & Hover/Focus Accessibility
  - [x] Private per-subject Text-Note Library (create, edit, re-index, delete) & Chat History
  - [x] Unified On-Device BM25 RAG across Notes, PDFs & Slide Annotations + Source References & No-Answer Gate
  - [x] Page-aware PDF Text Parsing & Hardened Encrypted BYOK AI (Gemini / Groq / Ollama)
  - [x] Background ML Kit OCR queue into SQLite `fts_slides` + Instant FTS5 Vault Search
  - [x] Weekly Timetable Auto-Matcher, Lecture Clarity Filter & Active-Recall Exam Revision Mode
- **Phase 3 — Portability (Planned):** 1-Tap Notes-to-PDF Export, Burst Capture, Local ZIP Backup & Restore.

---

## License

Built for students, by [@thisissaditya](https://github.com/thisissaditya).
