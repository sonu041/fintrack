---
type: epic
title: "FinTrack — Phase 1 Asset & Valuation Core"
parent: none
sources:
  - "_bmad-output/epic-fintrack-phase-1/prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md"
  - "_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/ux-epic-fintrack-phase-1.md"
  - "_bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md"
companions:
  - "_bmad-output/epic-fintrack-phase-1/prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md"
  - "_bmad-output/epic-fintrack-phase-1/prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.html"
  - "_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md"
  - "_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md"
  - "_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/ux-epic-fintrack-phase-1.md"
  - "_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html"
  - "_bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md"
  - "_bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.html"
after: []
refined: true
risk: medium
---

# FinTrack — Phase 1 Asset & Valuation Core

## Description

An offline-first, privacy-first Flutter personal wealth tracker enabling solo users to maintain dynamic asset categories in `INR (₹)`, capture periodic current total valuations (today or backdated) with instant delta feedback, correct historical entries, and visualize actual portfolio and category valuation trends on iOS and Android.

## Outcome

Solo users gain a calm, zero-server personal asset ledger that completes category valuation check-ins in under 8 seconds (`< 5s` target) and sustains 4+ weeks of tracking without spreadsheet fallback across iOS and Android release builds.

## Requirements

- **R1 (FR-1, FR-2):** Pre-seed editable `INR (₹)` starter asset categories (`Fixed Deposit` [Liquid], `Stock` [Liquid], `Mutual Fund` [Liquid], `PPF` [Locked]) on empty first launch and support local dynamic category creation and editing (`name`, `Liquid` | `Locked`, optional `icon`/`color`).
- **R2 (FR-12, FR-13):** Support non-destructive archival of active categories (hiding them from Dashboard cards and current Total Worth from the archive date onward while preserving history) plus viewing and unarchiving archived categories.
- **R3 (FR-11):** Persist all categories and valuation entries strictly on-device with zero network calls and format monetary values in `INR (₹)` up to 2 decimal places using Indian lakh/crore grouping.
- **R4 (FR-3, FR-4):** Open directly to Home Dashboard displaying Total Net Worth (`₹`), `Liquid` vs. `Locked` split, and active category cards with staleness indicators by aggregating each category's carry-forward valuation (`entry_date <= t`, tie-broken by latest creation timestamp, respecting archive cutoffs).
- **R5 (FR-5, FR-6):** Provide an inline `+` check-in sheet per active category showing previous valuation context, safe arithmetic evaluation (`+`, `-`, `*`, `/`) rounded to 2 decimal places, and an editable `entry_date` (defaulting to today, supporting backdating, blocking future dates, and keeping multiple same-day timestamped entries).
- **R6 (FR-7, FR-8):** Display a real-time absolute and percentage delta preview against the chronologically preceding valuation while typing, and trigger haptic feedback with immediate animated Dashboard and graph refresh on save.
- **R7 (INST-1):** Verify via local timed walkthrough benchmark across target devices that launch-to-saved check-in latency achieves Good (`< 8s`) or Excellent (`< 5s`).
- **R8 (FR-9):** Provide a reverse-chronological per-category valuation audit log supporting edit (`amount`, `entry_date`) and delete correction with immediate recalculation of totals and curves.
- **R9 (FR-10):** Render interactive actual-only valuation trend graphs (`1M`, `3M`, `6M`, `1Y`, `All`) on Home Dashboard and Category Detail with touch/scrub tooltips displaying exact date and `INR (₹)` valuation.
- **R10 (INST-2):** Confirm 4+ consecutive weeks of personal dogfooding check-in logs across all active categories with zero external spreadsheet fallback.
- **R11 (INST-3):** Pass automated regression tests (carry-forward aggregation, backdating, same-day tie-breaking, archive/unarchive cutoffs, Indian `₹` 2-decimal formatting) and airplane-mode smoke testing on iOS and Android release builds.

## Constraints

- **C1 (INV-1 — Offline-first & zero-server privacy):** All category and valuation data resides strictly on-device with zero user accounts, cloud sync, or analytics telemetry.
- **C2 (INV-2 — Category-level absolute check-ins):** Users enter current total category valuations in `INR (₹)` rather than deltas, preserving multiple timestamped entries on the same date.
- **C3 (INV-3 — Carry-forward continuity):** Portfolio Total Worth and `Liquid`/`Locked` splits on date $t$ carry forward each category's latest entry where `entry_date <= t` (tie-broken by latest creation timestamp) up to its archive cutoff.
- **C4 (INV-4 — Non-destructive archival):** Deleting a category archives it rather than erasing historical records and supports unarchival.
- **C5 (Validation rules):** Permit `₹0` and 2 decimals (paise); block negative values, division by zero, malformed arithmetic, future `entry_date`s, and duplicate active category names (case-insensitive).
- **C6 (UX Design System & Flow):** Follow single-hub 4-surface navigation (no bottom tab bar), Quiet Sovereign Ledger tokens (`DESIGN.md`), custom thumb-zone math keypad in `+` sheet, minimum `48×48dp` tap targets, and `tabular-nums` alignment (`EXPERIENCE.md`).
- **C7 (Architecture Contracts):** Use Drift (`^2.35.3`) + `drift_flutter` (`^0.3.0`) 2-table schema (`AD-1`), `double` with `roundToPaise` 2-decimal boundary normalization (`AD-2`), `flutter_riverpod` (`^3.5.0`) reactive streams (`AD-3`), `YYYY-MM-DD` local dates with UTC epoch ms tie-breaker (`AD-4`), and pure-Dart arithmetic parser + `fl_chart` (`^1.3.2`) + `intl` (`^0.20.3`) (`AD-5`).

## Done when

- All four chunky journey capabilities (`S1`–`S4`: dynamic categories & archival, carry-forward Dashboard, inline `+` check-in with live delta & backdating, actual trend graphs & audit log) work offline on iOS and Android release builds with zero data-loss or crash defects.
- Local timed benchmark (`INST-1`) demonstrates launch-to-saved check-in latency under `8s` (`< 5s` target).
- Personal 4-week dogfooding audit (`INST-2`) confirms sustained weekly/bi-weekly check-ins with zero spreadsheet fallback.
- Automated regression suite and airplane-mode smoke tests (`INST-3`) pass across carry-forward math, backdating, same-day tie-breaking, archive cutoffs, and `₹` lakh/crore formatting.

## Boundaries

- Out of scope for Phase 1: daily expense/cashflow tracking, Financial Goals module (Phase 2+, strictly decoupled from asset categories), Expected/Ideal or Goal-vs-Actual graph overlays, and Export/Import device-transfer backup.

## References

- prd — `_bmad-output/epic-fintrack-phase-1/prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md`, Requirements, Rules, Instrumentation, Chunky story slice map
- view — `_bmad-output/epic-fintrack-phase-1/prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.html`
- design — `_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md`, Colors, Typography, Components
- design — `_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md`, Information Architecture, Component Patterns, State Patterns, Key Flows
- design — `_bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html`, Interactive 4-Screen Prototype
- architecture — `_bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md`, Story seam contracts, Data schema and migrations, Component and state flows, Invariants and decisions (`AD-1`–`AD-5`), Stack

## Notes

- Open question: **OQ-2** — Select open-source license (e.g., MIT/Apache-2.0) and store privacy declaration text before public GitHub/store submission (Owner: User; non-blocking for `S1`–`S4`).
- Parked: **OQ-1** — Financial Goals module, Expected/Ideal & Goal-vs-Actual graph overlays, and Export/Import backup remain parked for Phase 2+.
- Decision: **2026-12-02** — Adopted finalized Epic PRD (`prd-epic-fintrack-phase-1.md`) into `epic-fintrack-phase-1.md` (`refined: true`).
- Decision: **2026-12-02** — Adopted finalized Epic UX Design (`DESIGN.md`, `EXPERIENCE.md`, `mockups/key-fintrack-flow.html`) and Epic Technical Design (`arch-epic-fintrack-phase-1.md`) into `epic-fintrack-phase-1.md` with zero contradictions.
- Decision: **2026-12-02** — Ordered the Phase 1 story slice linearly (`1 -> 2 -> 3 -> 4`) along one shared Flutter codebase lane: `1` bootstraps Drift, `CategoryRepository`, and `InrFormatter`; `2` builds the Home Dashboard and `PortfolioAggregator` on `1`'s store; `3` hooks inline `+` check-ins and `ValuationRepository` into `2`'s cards; `4` attaches trend graphs onto `2`'s Dashboard and audits `3`'s entries through `INST-2`/`INST-3` verification.
- Decision: **2026-12-02** — Approved and committed Refined Stories `1`–`4` (`refined: true`) on the repo store.
- Decision: **2026-12-04** — User scoped Phase 1 target runtimes strictly to **Web** (via `DriftWebOptions` + `sqlite3.wasm` / `drift_worker.js`) and **Android**; iOS and other desktop/native runtimes are out of Phase 1 scope.
