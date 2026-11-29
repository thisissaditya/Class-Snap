# Class Snap

Offline-first lecture slide organizer for college students with direct camera-to-folder capture, custom drag-to-reorder study sequences, and a dark-first Gen-Z Bento UI.

## Architecture
- **100% Local-First ($0 Infrastructure):** All photos, cropped scans, and SQLite + FTS5 indexes live in app-private storage (`app_vault/`).
- **State Management:** `flutter_riverpod`
- **Routing:** `go_router` with `280ms easeOutCubic` shared-element & fade transitions
- **UI & Motion:** `flutter_staggered_grid_view`, `flutter_animate`, `animations`, `google_fonts` (Plus Jakarta Sans & Inter)

## Build Phases
- **Phase 1 (Core MVP):** Bento Subject Dashboard, Photo-Only Direct Camera Overlay with 5-Min Study Voice Notes, Subject Picker Sheet, Folder Detail & Drag-to-Reorder, Full-Screen Pinch-Zoom Slide Viewer.
- **Phase 2 (Smarts & Revision):** Background ML Kit OCR queue + FTS5 instant search, Weekly Timetable auto-folder matching, Back-bench auto-crop, Exam Revision Mode.
- **Phase 3 (Portability):** 1-Tap Notes-to-PDF export, Burst capture, 15s AAC audio memos, Local ZIP backup & restore.
