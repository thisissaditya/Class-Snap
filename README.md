# Class Snap

Offline-first lecture slide organizer for college students with direct camera-to-folder capture, custom drag-to-reorder study sequences, and a dark-first Gen-Z Bento UI.

## Architecture
- **100% Local-First ($0 Infrastructure):** All photos, cropped scans, and SQLite + FTS5 indexes live in app-private storage (`app_vault/`).
- **State Management:** `flutter_riverpod`
- **Routing:** `go_router` with `280ms easeOutCubic` shared-element & fade transitions
- **UI & Motion:** `flutter_staggered_grid_view`, `flutter_animate`, `animations`, `google_fonts` (Plus Jakarta Sans & Inter)

## Build Phases
- **Phase 1 (Core MVP — Complete):** Bento Subject Dashboard, Photo-Only Direct Camera Overlay with 5-Min Study Voice Notes, Subject Picker Sheet, Folder Detail & Drag-to-Reorder, Full-Screen Pinch-Zoom Slide Viewer.
- **Phase 2 (Campus Notes Assistant, On-Device RAG & Smarts):**
  - **On-Device Notes Assistant (₹0, Offline-First):** Private per-subject text-note library, chunked SQLite + FTS5 / BM25 retrieval, strict subject-scoped filtering, deterministic **No-Answer Gate**, clickable **Source References** (supporting passages), persisted **Chat History**, and **PDF text parsing** (page-aware citations).
  - **Optional Encrypted BYOK AI:** Bring-your-own free Gemini / Groq API key (stored encrypted in Android Keystore) or local Ollama endpoint for grounded answer synthesis — works 100% locally without a key too.
  - **Smarts & Revision:** Background OCR queue into FTS5, Weekly Timetable auto-folder matching, Back-bench auto-crop, Exam Revision Mode.
- **Phase 3 (Portability):** 1-Tap Notes-to-PDF export, Burst capture, Local ZIP backup & restore.
