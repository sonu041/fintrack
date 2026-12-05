---
id: 3
type: story
title: "Inline + Check-In with Live Delta & Backdating"
parent: epic-fintrack-phase-1
covers: [R5, R6, R7]
after: [2]
refined: true
hitl: false
risk: medium
---

# Inline + Check-In with Live Delta & Backdating

## Description

Launches from Story 2's category card `+` button to deliver the 5-second absolute valuation check-in workflow via `ValuationRepository` and `ExpressionEvaluator`. Gives users previous-value context, custom thumb-zone math evaluation rounded to 2 decimal places, live absolute and percentage delta preview, editable backdatable `entry_date`, haptic save, and animated refresh of Story 2's Home Dashboard.

## Requirements

1. **Inline `+` check-in with math keypad and 2-decimal rounding** (R5 / FR-5)
   **Given** the user taps `+` (`≥ 48dp` target) on an active category card (whose last valuation is `₹4,20,000` on `14 Nov`)
   **When** the bottom sheet opens and the user enters `420000 + 25000.335` on the custom thumb-zone math keypad (`0–9`, `.`, `+`, `-`, `*`, `/`, `=`, `⌫`)
   **Then** the sheet displays the previous valuation context above the input, evaluates the expression safely to `₹4,45,000.34` (rounded to 2 decimal places), and saves a new timestamped entry without altering older entries.

2. **Live absolute and percentage delta preview** (R6 / FR-7)
   **Given** the user is typing a valid non-negative expression in the check-in sheet for a category with a prior valuation
   **When** a valid evaluated amount is produced (either for today or a selected backdate)
   **Then** the sheet displays the real-time absolute and percentage delta against the chronologically preceding valuation for that category (e.g., `+₹25,000.34 (+5.95% since Nov 14)`)
   **And** when no prior valuation exists before the selected `entry_date` (or prior valuation is `₹0`), percentage delta is omitted cleanly without division-by-zero errors.

3. **Editable date, historical backdating, and same-day preservation** (R5 / FR-6)
   **Given** the check-in sheet opens with `entry_date` defaulted to today
   **When** the user selects a past `entry_date` (e.g., `2026-08-15`) or saves two entries on the same `entry_date`
   **Then** future dates after today are disabled/blocked in the picker, past dates save accurately in chronological order, and saving a second entry on the same date keeps both timestamped entries in storage with the newer creation timestamp taking effect for that date.

4. **Validation guardrails on zero, negative, and malformed input** (R5 / FR-5)
   **Given** the user clears the input, enters an incomplete expression (`420000 +`), enters `420000 / 0`, or enters a negative result (`-500`)
   **When** live validation runs
   **Then** the `Save Valuation` CTA stays disabled with plain inline validation text (`"Amount cannot be negative"`, `"Cannot divide by zero"`, or `"Finish expression"`)
   **And** entering exact `₹0` keeps `Save Valuation` enabled so emptied accounts can be logged as `₹0`.

5. **Haptic save, animated refresh, and latency benchmark** (R6 / FR-8, R7 / INST-1)
   **Given** a valid valuation and `entry_date` are entered in the check-in sheet
   **When** the user taps `Save Valuation`
   **Then** tactile haptic feedback triggers (respecting OS Reduce Motion preferences on transitions), the sheet dismisses, and Story 2's Home Dashboard Total Worth, `Liquid`/`Locked` bar, and category card immediately update and animate without manual reload
   **And** a timed check-in benchmark confirms launch-to-saved check-in completes within `< 8s` (`< 5s` Excellent target).

## Boundaries

- Must not mutate or delete prior entries when saving a new check-in (entry editing/deletion belongs to Story 4).
- Must not prompt for delta entry or separate contribution-vs-return splits (`INV-2`).
- Must not break Story 2's carry-forward aggregation or archive cutoff rules (`C3`, `C4`).

## References

- parent — _bmad-output/epic-fintrack-phase-1/epic-fintrack-phase-1.md, Requirements (`R5`, `R6`, `R7`), Constraints (`C2`, `C5`, `C6`, `C7`)
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md, Colors, Typography, Shapes, Components
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#component-patterns
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#state-patterns
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#key-flows
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html, Inline + Check-In Sheet
- architecture — _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md, Story seam contracts (`ValuationRepository`, `ExpressionEvaluator`), Component and state flows, Invariants and decisions (`AD-1`, `AD-2`, `AD-3`, `AD-4`, `AD-5`)
