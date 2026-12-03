---
name: notebooklm-rag-ux
description: >-
  NotebookLM- and Craft-inspired grounded Q&A UX patterns for on-device RAG:
  segmented glass pill tabs, pulsing retrieval wave, chromatic citation halos,
  interactive source chips, and clear No-Answer state cards.
---

# NotebookLM-Inspired RAG UX

## Visual & Interaction Standards for `NotesAssistantScreen`
1. **Segmented Frosted Pill Switcher:**
   - Replace bare underline `TabBar`s with a sculpted pill switcher (`Ask Notes` | `Notes & PDFs`) inside a translucent pill track with an animated sliding active thumb (`AnimatedAlign` / `TabBar` indicator decoration).
2. **Contextual Welcome & Grounding Header:**
   - Show a compact scope banner (`Subject-Scoped · Local BM25 / BYOK Mode`) with a subtle pulsing emerald/cyan dot and tappable rounded starter prompt cards.
3. **Grounded Assistant Bubbles vs No-Answer Gate:**
   - **Verified Citations Card:** Elevated dark card with a thin luminous top-accent bar or gradient border glow (`accent` → `cyan`), clean typography (`height: 1.5`), and a **"Sources (N)"** tray of numbered citation pills `[1] Title · Location` showing exact match percentage badge.
   - **No-Answer Gate Card:** Distinct warm amber hairline border + icon badge (`No-Answer Gate · Not in your notes`) so abstention looks intentional, trustworthy, and verifiable.
4. **Thinking / Retrieving Shimmer:**
   - While retrieving chunks / synthesizing BYOK answers, show an animated shimmer pulse pill (`Searching subject chunks...`) right above the composer.
5. **Passage Inspector Sheet:**
   - Tapping any citation opens a polished frosted/elevated bottom sheet highlighting the exact passage, source badge (`Text Note` / `PDF Page X` / `Captured Slide`), and tabular match score ring/pill.
