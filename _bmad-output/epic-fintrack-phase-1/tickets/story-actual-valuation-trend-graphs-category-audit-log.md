---
id: 4
type: story
title: "Actual Valuation Trend Graphs & Category Audit Log"
parent: epic-fintrack-phase-1
covers: [R8, R9, R10, R11]
after: [3]
refined: true
hitl: true
risk: medium
---

# Actual Valuation Trend Graphs & Category Audit Log

## Description

Completes Phase 1 by embedding interactive actual-only valuation trend graphs (`1M`, `3M`, `6M`, `1Y`, `All`) with touch/scrub tooltips onto Story 2's Home Dashboard and Category Detail surfaces, and adding a reverse-chronological per-category audit log to edit or delete Story 3's entries. Closes Epic verification with an automated regression suite plus the user's 4-week personal dogfooding audit and offline Web/Android release smoke checks.

## Requirements

1. **Interactive actual valuation trend graphs on Dashboard and Category Detail** (R9 / FR-10)
   **Given** portfolio or category valuation entries span two or more dates in local storage
   **When** the user views the Home Dashboard Hero graph or taps a category card to open Category Detail and toggles `1M`, `3M`, `6M`, `1Y`, or `All`
   **Then** an interactive actual-only valuation curve renders using window-anchored event sampling (`windowStart`, distinct `entry_date` and `archived_date` cutoffs, and `today`)
   **And** touching or scrubbing along the curve displays a tooltip with the exact date and `INR (₹)` valuation at that point.

2. **Empty and single-point graph states** (R9 / FR-10)
   **Given** a category or portfolio has zero entries or entries on fewer than two distinct dates in the selected window
   **When** the trend graph area renders
   **Then** it shows the baseline point or calm `"Log 2+ dates to plot your trend"` state without axis distortion or runtime errors.

3. **Category audit log inspection and entry editing** (R8 / FR-9)
   **Given** the user opens Category Detail for any category
   **When** they view the reverse-chronological timestamped log (showing creation times when multiple entries share a date) and edit an entry's `amount` (rounded to 2 decimals, blocking `< 0`) or `entry_date` (blocking future dates)
   **Then** the edited entry persists in Drift and both the Category Detail curve and Story 2's Home Dashboard Total Worth / trend curve recalculate immediately.

4. **Entry deletion with confirmation** (R8 / FR-9)
   **Given** the user selects Delete on an erroneous entry in Category Detail
   **When** they confirm the two-step deletion prompt
   **Then** the entry is removed from Drift, the Category Detail graph and Dashboard Total Worth/staleness pill recalculate immediately, and if no entries remain the category returns to `₹0` (`"No entries yet"`).

5. **Automated offline regression suite** (R11 / INST-3)
   **Given** the Phase 1 automated test suite runs offline
   **When** unit and widget tests execute
   **Then** all tests pass covering carry-forward aggregation across staggered dates, backdated historical insertion, same-date timestamp tie-breaking, archive/unarchive cutoffs on `archived_date`, inline expression validation and 2-decimal rounding, and `en_IN` 2-decimal formatting.

6. **Release Web/Android smoke checks and personal dogfooding parity** (R10 / INST-2, R11 / INST-3)
   **Given** builds are generated for Web and Android
   **When** the user completes offline smoke testing across all four surfaces on Web and Android builds and conducts a 4-week personal portfolio dogfooding audit
   **Then** zero crashes or local data-loss defects occur across Web and Android builds
   **And** personal check-in logs confirm 4+ consecutive weeks of tracking active categories with zero spreadsheet fallback.

## Boundaries

- Must not add Expected/Ideal trend curves, Goal-vs-Actual overlays, Financial Goals screens, or Export/Import device transfer in Phase 1.
- Must not break Story 3's `< 8s` (`< 5s` target) `+` check-in flow or Story 1's non-destructive category archival behavior.

## References

- parent — _bmad-output/epic-fintrack-phase-1/epic-fintrack-phase-1.md, Requirements (`R8`, `R9`, `R10`, `R11`), Constraints (`C1`–`C7`), Done when
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md, Colors, Typography, Components
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#key-flows
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#state-patterns
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html, Home Dashboard & Category Detail
- architecture — _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md, Story seam contracts (`ValuationRepository`, `PortfolioAggregator`), Component and state flows (`Trend Series Sampling`), Invariants and decisions (`AD-1`–`AD-5`)

## Notes

- HITL steps (`INST-2`, `INST-3`): The user personally runs the 4-week real-portfolio dogfooding check-in audit (`KR-2`) and confirms offline smoke testing on Web and Android builds prior to Epic closure (iOS/other runtimes excluded from Phase 1 scope).
