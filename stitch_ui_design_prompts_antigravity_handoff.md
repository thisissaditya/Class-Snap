# Stitch UI Design Prompts & Antigravity Handoff Guide

Use this file directly inside **Stitch** to generate a cohesive, Gen-Z aesthetic mobile UI for your offline-first lecture slide organizer. Every screen below maps 1:1 to a Flutter feature module in `technical_blueprint_antigravity.html`.

---

## 1. Global Design System Prompt (Paste First in Stitch)

> **Prompt:**
> Design a modern, Gen-Z mobile productivity app UI for college students who photograph lecture slides in class and organize them by subject for exam revision.
>
> **Visual Aesthetic:**
> - **Theme:** Dark-mode first (`#0B0D12` deep obsidian canvas, `#151922` elevated card surfaces, `1px solid #262C3A` subtle hairline borders) with a clean Light Mode counterpart (`#F8FAFC` canvas, `#FFFFFF` cards, `#E2E8F0` borders).
> - **Layout Style:** Tactile Bento-grid cards with generous rounded corners (`20px` on cards, `14px` on inner tiles, `999px` pill badges). Zero muddy drop shadows; rely on crisp borders, spacing, and subtle tinted accents.
> - **Color Accents:** High-contrast crisp white typography (`#F8FAFC`) and muted slate secondary text (`#94A3B8`), paired with vibrant subject pastel/neon accents: Electric Indigo (`#6366F1`), Mint (`#10B981`), Amber (`#F59E0B`), Coral (`#F43F5E`), and Cyan (`#06B6D4`).
> - **Typography:** Clean geometric sans-serif (Inter / Plus Jakarta Sans style), bold tight-tracked display headings, tabular numbers for slide counts and percentages.
> - **Vibe:** Fast, distraction-free, minimalist, tactile—feels like a blend of Notion, Arc, and a pro camera app. Mobile viewport `390 x 844` (iOS/Android cross-platform safe areas).

---

## 2. Phase 1 Screen Prompts (Core MVP)

### Screen 1: Bento-Grid Subject Dashboard (Home)
> **Prompt:**
> Create the Home Dashboard screen using the Global Design System.
> - **Top Header:** Clean greeting or app title on the left, with a minimalist Search icon button and Timetable/Calendar icon button on the right.
> - **Hero / Active Class Banner (Compact):** A sleek subtle pill bar right below the header showing the currently active class if matched (e.g., *"Live Now: Operating Systems • Tap to Snap"* with a pulsing green dot).
> - **Main Body:** An asymmetric 2-column **Bento Grid** of Subject Folders (e.g., *Operating Systems*, *DBMS*, *Computer Networks*, *Discrete Math*). Each Bento card shows:
>   - Subject accent color bar or tinted icon badge in the top-left.
>   - Bold subject name and total slide count (e.g., *"24 slides"*).
>   - A sleek circular **revision progress ring** (e.g., *"72%"*) in the bottom-right corner.
> - **Bottom Action Bar:** A centered, tactile floating pill button with a crisp Camera icon labeled **"Snap Slide"** (primary Indigo accent) plus a subtle **"+"** button beside it to create a new subject folder.

### Screen 2: Minimalist Direct-Capture Camera Overlay
> **Prompt:**
> Create the in-app Camera Capture screen designed for fast use in a dimly lit lecture hall.
> - **Background:** Full-screen live camera viewfinder showing a slightly angled classroom projector slide.
> - **Top Floating Bar:** Translucent dark frosted glass pill (`rgba(15, 23, 42, 0.72)`) centered at the top displaying the currently selected subject folder with its color dot and a small dropdown chevron (e.g., `[● Operating Systems ▾]`). Include a subtle *"Auto"* tag when matched by timetable.
> - **Right-Edge Minimalist Toggles:** Compact floating icon buttons for Flash, **Auto-Crop/Straighten** mode (document frame icon), and **Burst Mode** toggle.
> - **Bottom Controls:** Clean centered circular shutter button with a crisp outer ring, a small thumbnail preview of the last snapped slide on the bottom-left (showing a quick count badge during burst capture), and a "Done / View Folder" shortcut on the bottom-right.

### Screen 3: Quick Subject Picker Bottom Sheet
> **Prompt:**
> Create a sleek dark-mode bottom sheet that slides up over the camera or dashboard when switching or creating a subject folder.
> - Rounded top corners (`24px`), subtle drag handle at the top.
> - Horizontal or 2-column grid of subject pills with color dots and slide counts; the active subject has a crisp highlighted border and checkmark.
> - At the bottom: a clean inline **"+ New Subject"** row where the user can type a name and pick one of 5 accent color circles without leaving the sheet.

### Screen 4: Subject Folder Detail & Drag-to-Reorder View
> **Prompt:**
> Create the Subject Folder screen for *"Operating Systems"*.
> - **Top App Bar:** Back arrow, bold subject title with accent color dot, and action icons on the right: **"Study Mode"** pill button (Mint/Indigo), **Export PDF** icon, and a Grid/List toggle.
> - **Sub-header:** Shows *"24 Slides • Drag to set study order"* and a subtle filter strip (*All*, *Pending*, *Revise Again*, *Mastered*).
> - **Main Content:** A clean vertical list (or 2-column card grid) of captured lecture slides in custom study order. Each slide card displays:
>   - Bold sequence number badge (`01`, `02`, `03`).
>   - Crisp slide thumbnail preview.
>   - Optional topic title (e.g., *"Deadlock Prevention"*), date captured, and tiny status icons if it has a text note or 15-sec audio memo attached.
>   - A subtle 6-dot drag handle on the right; show one card slightly elevated with an Indigo border to illustrate active drag-and-drop reordering.

### Screen 5: Full-Screen Slide Viewer + Context Note & Audio Drawer
> **Prompt:**
> Create the Full-Screen Slide Viewer screen.
> - **Canvas:** Pure dark background (`#000000`) with a high-contrast lecture slide centered and pinch-zoom ready.
> - **Top Overlay:** Minimal translucent bar with Back button, slide position indicator (*"4 / 24"*), *"Straighten"* crop icon, and delete icon.
> - **Bottom Collapsible Context Sheet:** A compact dark frosted drawer at the bottom showing:
>   - Editable topic title line.
>   - Short sticky note text preview (e.g., *"Prof said Banker's Algorithm numerical is guaranteed in mid-sem"*).
>   - A sleek inline **15-second Audio Memo bar** with a play/pause button, minimalist waveform bars, duration (`0:12`), and a press-and-hold mic button to record.

---

## 3. Phase 2 & Phase 3 Screen Prompts (Smarts, Revision & Portability)

### Screen 6: Offline OCR Instant Search Screen
> **Prompt:**
> Create the Global Offline Search screen.
> - **Top Search Bar:** Full-width rounded search input (`16px` radius) with autofocus cursor, search icon, and clear button. Example typed query: `"Deadlock"`.
> - **Subtle Label:** *"Searching offline across 142 slides"* (highlights zero-internet speed).
> - **Results List:** Clean dark cards showing the slide thumbnail on the left, subject color pill (*Operating Systems*) + slide sequence (`#04`), and a 2-line OCR text snippet with the matched word **"Deadlock"** highlighted in soft Indigo tint.

### Screen 7: Exam Revision Mode (Active Study)
> **Prompt:**
> Create the distraction-free Exam Revision Mode screen.
> - **Top Progress Bar:** Thin segmented or linear progress bar showing revision completion (*"14 of 24 Revised"*), plus an Exit (`X`) button.
> - **Center Stage:** Large swipeable slide card showing the lecture photo clearly, with a subtle toggle pill to peek at the attached text note or play the 15-second voice memo.
> - **Bottom Action Controls:** Two clear, tactile pill buttons side by side: **"Revise Again"** (Amber outline/tint) on the left and **"Mastered"** (Mint green fill) on the right, designed for fast one-handed thumb tapping.

### Screen 8: Weekly Class Timetable Setup
> **Prompt:**
> Create the Weekly Timetable screen for Timetable-Aware Auto-Folder matching.
> - **Day Selector Strip:** Horizontal row of circular/pill day chips (`Mon`, `Tue`, `Wed`, `Thu`, `Fri`, `Sat`) with the active day highlighted in Indigo.
> - **Schedule Timeline:** Clean vertical list of time-slot cards (e.g., *10:00 AM – 11:00 AM • Operating Systems* with Indigo left accent stripe; *11:15 AM – 12:15 PM • DBMS* with Mint stripe).
> - **Bottom CTA:** Full-width subtle outlined button **"+ Add Class Slot"** that opens a quick time + subject picker.

### Screen 9: PDF Export & Local ZIP Backup Sheet
> **Prompt:**
> Create a clean Settings / Export & Backup screen.
> - **Section 1 — Notes to PDF:** Card showing selected subject, slide count, toggle for *"Include slide numbers & topic titles"*, and a primary **"Generate & Share PDF"** button.
> - **Section 2 — Local Storage & Backup:** Clean storage usage meter (e.g., *"Local Vault: 48.2 MB • 100% Offline"*) with two clear action rows: **"Export Full Backup (.zip)"** and **"Restore from Backup (.zip)"**.

---

## 4. Stitch-to-Antigravity Handoff Mapping

When moving designs from **Stitch** into **Antigravity**, reference this exact mapping table so every screen lands in the right Flutter module:

| Stitch Screen | Target Flutter File Path | Build Phase | Connected Riverpod Providers / Services |
| :--- | :--- | :--- | :--- |
| 1. Bento Dashboard | `lib/features/dashboard/dashboard_screen.dart` | Phase 1 | `subjectsProvider`, `activeClassProvider` (Phase 2) |
| 2. Camera Overlay | `lib/features/camera/camera_screen.dart` | Phase 1 & 3 | `cameraControllerProvider`, `selectedSubjectProvider` |
| 3. Subject Picker Sheet | `lib/features/dashboard/widgets/subject_picker_sheet.dart` | Phase 1 | `subjectsProvider` |
| 4. Folder & Reorder | `lib/features/folder_detail/folder_detail_screen.dart` | Phase 1 | `slidesBySubjectProvider`, `reorderSlidesController` |
| 5. Slide Viewer + Memo | `lib/features/slide_viewer/slide_viewer_screen.dart` | Phase 1 & 3 | `slideDetailProvider`, `audioMemoService` |
| 6. OCR Search | `lib/features/ocr_search/search_screen.dart` | Phase 2 | `ocrSearchProvider`, `ocrQueueService` |
| 7. Exam Revision Mode | `lib/features/revision/revision_screen.dart` | Phase 2 | `revisionSessionProvider` |
| 8. Weekly Timetable | `lib/features/timetable/timetable_screen.dart` | Phase 2 | `timetableProvider` |
| 9. PDF & ZIP Backup | `lib/features/export_backup/export_backup_screen.dart` | Phase 3 | `pdfExportService`, `zipBackupService` |