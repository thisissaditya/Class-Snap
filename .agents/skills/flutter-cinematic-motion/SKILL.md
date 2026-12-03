---
name: flutter-cinematic-motion
description: >-
  Smooth 60fps/120Hz Flutter micro-interactions, Hero morphs, AnimatedTheme
  Light/Dark transitions, spring tactile press feedback, and staggered reveals
  tuned for Impeller and Web.
---

# Flutter Cinematic Motion Standards

## Motion Principles (GoodNotes + Material Motion)
Motion should clarify spatial hierarchy and reward every touch without feeling sluggish or noisy.

## Required Patterns
1. **Smooth Theme Morph (`AnimatedTheme`):**
   - Wrap the themed UI subtree or `MaterialApp.router` with smooth `themeAnimationDuration: Duration(milliseconds: 320)` and `themeAnimationCurve: Curves.easeInOutCubic` so switching Light ↔ Dark glides smoothly instead of cutting abruptly.
2. **Bento-to-Folder Continuity (`Hero` + Directional Shared Transitions):**
   - Share `Hero` tags cleanly on subject badges/dots (`tag: 'subject-badge-${subject.id}'`) and titles or use `SharedAxisTransition` / spring-eased scale-fade route transitions (`280–340ms`, `Curves.easeOutCubic`).
3. **Tactile Spring Press (`SpringTactile`):**
   - `scaleDown: 0.96` with `AnimatedScale(curve: Curves.easeOutBack)` + subtle opacity sheen + crisp `HapticFeedback.selectionClick()` / `mediumImpact()`.
4. **Animated Progress & Counts:**
   - Custom-painted progress rings (`TweenAnimationBuilder` with `Curves.easeOutCubic`) using gradient sweep/glow cap + animated stat pill shifts (`AnimatedSwitcher`).
5. **Staggered Entrance Without Jank:**
   - Stagger grid/list cards using `flutter_animate` capped at `delay: 40ms * (index % 8)` so fast scrolls remain crisp, fading and sliding up smoothly (`slideY(begin: 0.07, end: 0)` + `fadeIn`).
6. **Impeller & Web GPU Discipline:**
   - Never apply `BackdropFilter` inside scrolling list tiles (causes shader/overdraw spikes). Reserve `BackdropFilter` strictly for persistent floating docks, top overlays, and modal sheets.
