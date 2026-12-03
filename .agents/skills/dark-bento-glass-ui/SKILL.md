---
name: dark-bento-glass-ui
description: >-
  Craft- and Arc-inspired Deep Midnight Bento + Subtle Subject Glows + Frosted
  Glass Dock design system for Flutter dark & light UIs. Use when designing or
  refining cards, surfaces, docks, ambient glows, and color hierarchy in Class Snap.
---

# Dark Bento & Frosted Glass UI System (Deep Midnight Style)

## Core Aesthetic Philosophy (Craft + Arc + Apple Bento)
Dark mode must feel **crafted, luminous, and spatial** — never flat monochrome grey. Preserve Light Mode clarity while giving Dark Mode tactile depth via stepped luminance, soft ambient glows, subtle subject radial tinting, and frosted glass navigation docks.

## Surface & Color Hierarchy
1. **Canvas (`#090B10`):** Deep obsidian slate (never pure `#000000`, avoids halation).
2. **Stepped Dark Cards (`#121620` → `#181D2B`):**
   - Never leave dark cards flat! Give every Bento subject card a subtle **top-left radial wash** (`accent.withValues(alpha: 0.12)` fading cleanly to `darkSurface`) plus a **luminous hairline border** gradient (brighter top-left edge `accent.withValues(alpha: 0.34)` / `white.withValues(alpha: 0.12)`, soft bottom-right fade).
3. **Ambient Mesh Header Canvas:**
   - Render 2 soft non-competing `RadialGradient` ambient orbs behind the top-right (`indigo`) and top-left/lower accent (`cyan` or active subject color at `0.07–0.12` alpha) wrapped in `IgnorePointer`.
4. **Text Contrast Hierarchy:**
   - Headings: `#F8FAFC` (crisp crispness, `-0.4` letter spacing on Plus Jakarta Sans).
   - Secondary body: `#94A3B8`.
   - Tabular figures (`fontFeatures: [FontFeature.tabularFigures()]`) for every metric, slide count, match %, and audio timestamp.

## Frosted Glass Pill Dock (Arc Vibe)
- Bottom persistent floating action bar uses `ClipRRect` + `BackdropFilter(sigmaX: 18, sigmaY: 18)` (kept to 1–2 blurred anchors max for 60fps/120Hz GPU headroom!).
- Translucent dock shell (`rgba(17, 21, 31, 0.78)` in dark / `rgba(255, 255, 255, 0.85)` in light) with crisp 1px rim highlight and primary CTA pill (`Snap Slide` with subtle gradient sheen) + secondary action icon circles (`+`, `Ask AI`).

## Light Mode Preservation
- Keep Light Mode's crisp `#F8FAFC` canvas, tinted `accent.withValues(alpha: 0.08)` Bento surfaces, and `#E2E8F0` borders intact so both themes feel flagship.
