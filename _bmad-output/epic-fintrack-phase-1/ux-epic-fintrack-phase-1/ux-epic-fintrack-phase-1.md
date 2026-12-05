---
title: FinTrack Phase 1 — Epic UX Design
template: ux-epic
label: Epic UX Design
version: 1.0.0
status: final
created: "2026-12-02"
updated: "2026-12-02"
sources:
  - "../epic-fintrack-phase-1.md"
  - "../prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md"
companions:
  - "EXPERIENCE.md"
  - "DESIGN.md"
---

# FinTrack Phase 1 — Epic UX Design

## Table of Contents
- [Context and inherited system](#context-and-inherited-system) — Epic PRD/ticket links and standalone design tokens
- [Screens and IA](#screens-and-ia) — Single-hub 4-surface navigation and FR mapping
- [Flows and journeys](#flows-and-journeys) — Numbered flows in `EXPERIENCE.md#key-flows`
- [States and edge cases](#states-and-edge-cases) — State matrix and check-in storyboard `K0`–`K3`
- [Component and visual deltas](#component-and-visual-deltas) — Quiet Sovereign Ledger palette and component specs
- [Microcopy and accessibility](#microcopy-and-accessibility) — Voice rules, tap targets, and dynamic type
- [Mockups and visual references](#mockups-and-visual-references) — Promoted 4-screen interactive prototype
- [System impact and deferred](#system-impact-and-deferred) — Phase 2+ deferred UX scope

## Context and inherited system
- **Epic Spec:** [epic-fintrack-phase-1.md](../epic-fintrack-phase-1.md) (`R1`–`R11`, `C1`–`C5`)
- **Epic PRD:** [prd-epic-fintrack-phase-1.md](../prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md) (`FR-1`–`FR-13`, `UJ-1`–`UJ-5`)
- **Inherited System:** None (`modules.core-tools.design_system` is unset and no parent `ux-system` exists). Standalone visual tokens live in [`DESIGN.md`](DESIGN.md) alongside [`EXPERIENCE.md`](EXPERIENCE.md).

## Screens and IA
Single-hub navigation without a bottom tab bar: **Home Dashboard** acts as the root surface with top-right `Manage`, inline `+` check-in bottom sheet, and **Category Detail** drill-down.

| Surface | Reached from | Purpose | Covers FR / R |
| :--- | :--- | :--- | :--- |
| **Home Dashboard** | App launch (cold/warm) | Hero Worth Card (`Total Net Worth`, `Liquid`/`Locked` split bar, embedded actual trend graph `1M`–`All`) + active category cards with staleness badges and `+` triggers | `FR-1`, `FR-3`, `FR-4`, `FR-10`, `FR-11` (`R1`, `R3`, `R4`, `R9`) |
| **Inline `+` Check-In Sheet** | Tap `+` on active category card | Bottom sheet with previous valuation, custom thumb-zone math keypad (`0–9`, `+`, `-`, `*`, `/`, `=`), live delta & `%` preview, editable `entry_date`, haptic save | `FR-5`, `FR-6`, `FR-7`, `FR-8` (`R5`, `R6`, `R7`) |
| **Category Detail** | Tap category card body | Per-category actual valuation trend graph (`1M`–`All` + scrub tooltip) + reverse-chronological timestamped log with edit/delete | `FR-9`, `FR-10` (`R8`, `R9`) |
| **Category Manager** | Top-right `Manage` action on Home Dashboard | Create/edit dynamic categories (`name`, `Liquid`/`Locked`, icon/color), archive active categories, view & unarchive archived | `FR-2`, `FR-12`, `FR-13` (`R1`, `R2`) |

## Flows and journeys
Full numbered flows (`Flow 1 — Quick Portfolio Check-In`, `Flow 2 — Backdated Historical Entry & Correction`, `Flow 3 — Dynamic Category Creation, Archive & Unarchive`) are specified in [`EXPERIENCE.md#key-flows`](EXPERIENCE.md#key-flows).

## States and edge cases
Surface state matrix (`First-launch seeded`, `Empty graph < 2 points`, `All categories archived`, `Zero ₹0`, `Invalid math / div-by-zero / negative`, `Backdated entry`, `Same-date multiple check-ins`, `Offline`) and check-in storyboard (`K0`–`K3`) are specified in [`EXPERIENCE.md#state-patterns`](EXPERIENCE.md#state-patterns).

## Component and visual deltas
Confirmed **Quiet Sovereign Ledger** direction (warm stone light `#F7F6F2` and forest-slate dark `#0F1413`, emerald Liquid `#0F766E`/`#2DD4BF`, warm amber Locked `#B45309`/`#F59E0B`, tabular numerals `tabular-nums`, and custom math keypad inside Check-In Sheet). Visual tokens live in [`DESIGN.md`](DESIGN.md); component behaviors live in [`EXPERIENCE.md#component-patterns`](EXPERIENCE.md#component-patterns).

## Microcopy and accessibility
Calm ledger microcopy (`Voice and Tone`) and `48×48dp` mobile tap-target + dynamic-type + Reduce Motion floor are specified in [`EXPERIENCE.md#voice-and-tone`](EXPERIENCE.md#voice-and-tone) and [`EXPERIENCE.md#accessibility-floor`](EXPERIENCE.md#accessibility-floor).

## Mockups and visual references
- Promoted interactive prototype: [`mockups/key-fintrack-flow.html`](mockups/key-fintrack-flow.html) (all 4 surfaces interactive across Light/Dark and Populated/Seeded/Error/All-Archived states; [`EXPERIENCE.md`](EXPERIENCE.md) wins on any conflict).

## System impact and deferred
Standalone epic (`no parent ux-system`); Phase 2+ UX surfaces (Financial Goals, Expected/Ideal & Goal-vs-Actual graph overlays, Export/Import) remain deferred.
