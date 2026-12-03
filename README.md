# Class Snap

An offline-first lecture slide vault and on-device RAG study assistant for college students — zero cloud lock-in, zero backend cost, and zero digital footprint by default.

Class Snap turns messy phone galleries into subject-scoped study sequences: snap slides directly into an app-private vault, attach 5-minute study voice notes, reorder topics for exam prep, and ask grounded questions over your own notes and PDFs with verifiable passage citations.

---

## The Core Workflow

1. **Snap & Tag (`CameraScreen`)** — Open directly to a photo-only viewfinder (no video mode). Capture slides straight into app-private `app_vault/` storage so lecture photos never pollute your personal gallery.
2. **Attach Voice Context (`VoiceNoteBar`)** — Record up to 5 minutes of AAC audio explaining *how* to study a slide or what the professor emphasized.
3. **Sequence for Study (`FolderDetailScreen`)** — Drag-and-drop slides into your custom exam study order, persisted via atomic SQLite batch transactions, and track revision status (`Pending`, `Revise Again`, `Mastered`).
4. **Ask Your Notes (`NotesAssistantScreen`)** — Add private text notes or import lecture PDFs, then ask questions scoped strictly to that subject. Inspect exact supporting passages, or get a deterministic **"Not found in your notes"** response when your material doesn't cover the topic.

---

## Architecture & Zero-Cost Design (₹0)

Most student AI apps rely on a shared cloud database and embedded API keys, which hit free-tier storage caps, leak keys in decompiled APKs, and expose private notes. Class Snap eliminates the shared backend entirely:

| Layer | Implementation | Why |
|---|---|---|
| **Storage & Search** | `sqflite` + SQLite **FTS5** (`class_snap.db`) | Every phone holds its own database — no 512 MB shared ceiling, works offline in lecture halls. |
| **Media Vault** | App-private `app_vault/` (`LocalFileService`) | Slides and `.m4a` voice memos stay isolated from the system gallery with portable relative paths. |
| **On-Device RAG** | Pure-Dart BM25 + overlapping chunker (`RagEngine`) | Runs locally in milliseconds with subject-scoped pre-filtering and a deterministic No-Answer Gate. |
| **Optional AI (BYOK)** | `flutter_secure_storage` + Gemini / Groq / Ollama | Bring your own free API key (stored in Android Keystore) or point to local Ollama. Works 100% locally even without a key. |
| **State & Routing** | `flutter_riverpod` + `go_router` | Reactive per-subject providers with smooth `280ms easeOutCubic` transitions and Dark/Light themes. |

---

## Security & Privacy Guarantees

- **Strict Subject-Scoped Retrieval:** Queries filter `subject_id` at both the SQLite query boundary and the in-memory `RagEngine` boundary — notes from one subject never bleed into another.
- **Deterministic No-Answer Gate:** Queries below the relevance threshold (`minRelevanceScore = 0.16`) are rejected locally without invoking an external LLM, preventing hallucinations and saving API quota.
- **Prompt-Injection Boundaries:** Retrieved passages are wrapped in explicit `<passage>` delimiters and treated strictly as untrusted reference text when sent to a BYOK model.
- **Hardened PDF Ingestion:** Validates `%PDF-` magic bytes and enforces a 10 MB size cap before extracting page-numbered chunks (`PdfParserService`).
- **Encrypted Key Storage:** Optional BYOK API keys are stored in Android Keystore via `flutter_secure_storage` (never hardcoded in the APK or logged).

---

## Quick Start

### Prerequisites
- Flutter SDK (`>=3.4.0 <4.0.0` Dart SDK)
- Android SDK (for APK builds, `minSdk 23`) or Chrome (for web UI preview)

### Run Locally
```bash
git clone https://github.com/thisissaditya/Class-Snap.git
cd Class-Snap
flutter pub get
```

Run tests and static analysis:
```bash
flutter analyze
flutter test
```

Launch Web preview (uses in-memory demo data on Chrome):
```bash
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
├── app.dart                              # GoRouter routes & Dark/Light theme provider
├── main.dart                             # App entrypoint & portrait orientation lock
├── core/
│   ├── database/
│   │   ├── db_helper.dart                # SQLite v2 + FTS5 triggers (slides, notes, chunks, chat)
│   │   └── models/                       # Subject, SlideItem, NoteItem, NoteChunk, ChatMessage
│   ├── storage/local_file_service.dart   # App-private app_vault/ media & audio path manager
│   └── theme/                            # Gen-Z Bento tokens, typography, motion primitives
└── features/
    ├── dashboard/                        # Bento Subject Grid, revision rings, Subject Picker
    ├── camera/                           # Photo-only capture overlay + 5-min voice note recorder
    ├── folder_detail/                    # Drag-to-reorder study list, grid view, status filters
    ├── slide_viewer/                     # Pinch-zoom PhotoViewGallery + VoiceNoteBar player
    └── assistant/
        ├── notes_assistant_screen.dart   # Ask Notes (RAG) + Notes & PDFs library tabs
        ├── providers/                    # Subject-scoped notes, chunking, chat history, BYOK
        ├── services/
        │   ├── rag_engine.dart           # Chunking, BM25 scorer, No-Answer Gate, citations
        │   ├── pdf_parser_service.dart   # Magic-byte check & page-numbered text extraction
        │   └── byok_ai_service.dart      # Encrypted BYOK (Gemini / Groq / Ollama) synthesizer
        └── widgets/byok_settings_sheet.dart
```

---

## Roadmap

- **Phase 1 — Core Vault (Complete):** Bento Subject Dashboard, Photo-Only Direct Camera, 5-Min Study Voice Notes, Subject Picker, Drag-to-Reorder Study Sequences, Pinch-Zoom Slide Viewer.
- **Phase 2 — Campus Notes Assistant & Smarts (In Progress):**
  - [x] Private per-subject Text-Note Library & Chat History
  - [x] On-Device BM25 RAG, Source References & No-Answer Gate
  - [x] Page-aware PDF Text Parsing & Encrypted BYOK AI (Gemini / Groq / Ollama)
  - [ ] Background ML Kit OCR queue into FTS5
  - [ ] Weekly Timetable Auto-Matcher & Exam Revision Mode
- **Phase 3 — Portability (Planned):** 1-Tap Notes-to-PDF Export, Burst Capture, Local ZIP Backup & Restore.

---

## License

Built for students, by [@thisissaditya](https://github.com/thisissaditya).
