---
id: 2
type: story
title: "Home Dashboard & Carry-Forward Net Worth"
parent: epic-fintrack-phase-1
covers: [R3, R4]
after: [1]
refined: true
hitl: false
risk: medium
---

# Home Dashboard & Carry-Forward Net Worth

## Description

Builds on Story 1's Drift store, `CategoryRepository`, and `InrFormatter` to launch FinTrack directly into the single-hub Home Dashboard. Computes and displays Total Net Worth in Indian lakh/crore `INR (₹)` grouping, the proportional `Liquid` vs. `Locked` split bar, and active category cards with staleness badges using carry-forward aggregation across staggered and archived history.

## Requirements

1. **Instant Home Dashboard on launch** (R3 / FR-11, R4 / FR-3)
   **Given** the user opens FinTrack cold or warm with active categories in local storage
   **When** the initial route renders
   **Then** the user lands directly on the single-hub Home Dashboard (with no bottom tab bar) showing Total Net Worth formatted in Indian `INR (₹)` grouping (`₹12,50,000` / `₹12,50,000.50`), a proportional `Liquid` vs. `Locked` split bar, a `Manage` navigation action, and active category cards each with a `≥ 48dp` `+` check-in button.

2. **Empty-entry and all-archived dashboard states** (R4 / FR-3)
   **Given** active categories have no valuation entries yet, or all categories have been archived
   **When** the Home Dashboard renders
   **Then** categories with zero entries display `₹0` and a `"No entries yet"` pill (with a gentle first check-in prompt on fresh launch)
   **And** when all categories are archived, the Dashboard displays `₹0` current Total Worth and an `"All categories archived"` card linking directly to Category Management.

3. **Carry-forward portfolio aggregation across staggered dates** (R4 / FR-4)
   **Given** `Stock` was last updated on `2026-11-28` (`₹5,00,000`) and `PPF` was last updated on `2026-11-10` (`₹2,00,000`)
   **When** the portfolio carry-forward calculation evaluates `2026-12-02` (and intermediate date `2026-11-20`)
   **Then** on `2026-12-02` Total Net Worth equals `₹7,00,000` (`Liquid: ₹5,00,000`, `Locked: ₹2,00,000`), and each category card shows its accurate relative staleness badge (`4d ago`, `22d ago`)
   **And** when multiple entries exist for a category on the same `entry_date`, the entry with the latest creation timestamp determines that date's value.

4. **Archive cutoff respected in current vs. historical totals** (R4 / FR-4)
   **Given** `Fixed Deposit` (`₹3,00,000` on `2026-10-01`) was archived on `2026-11-15`
   **When** the Dashboard displays today (`2026-12-02`) vs. historical evaluation for `2026-11-01`
   **Then** `Fixed Deposit` does not appear on today's active Dashboard cards and contributes `₹0` to today's Total Net Worth (`2026-11-15 <= 2026-12-02`)
   **And** historical evaluation for `2026-11-01` (`2026-11-01 < 2026-11-15`) still includes its `₹3,00,000` carry-forward contribution.

5. **Light/dark visual parity and dynamic type legibility** (R3 / FR-11, R4 / FR-3)
   **Given** the device uses Light mode, Dark mode, or large OS font scaling
   **When** the Home Dashboard displays multi-crore `INR (₹)` totals and category cards
   **Then** surfaces and liquidity cues follow `DESIGN.md` light/dark tokens (`#F7F6F2` / `#0F1413`, emerald Liquid, amber Locked) and numerals align tabularly without clipping or horizontal overflow.

## Boundaries

- Must not display or compute daily expense budgets, Financial Goals, or Expected/Ideal projections on the Dashboard.
- Must not compute trend graph scrubbing or entry editing here (owned by Story 4), though the Hero card layout accommodates the trend graph slot cleanly.
- Must not modify Story 1's category creation/archival semantics (`INV-4`).

## References

- parent — _bmad-output/epic-fintrack-phase-1/epic-fintrack-phase-1.md, Requirements (`R3`, `R4`), Constraints (`C1`, `C3`, `C6`, `C7`)
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md, Colors, Typography, Layout & Spacing, Components (`hero-worth-card`, `category-card`)
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#information-architecture
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#state-patterns
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html, Home Dashboard
- architecture — _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md, Story seam contracts (`PortfolioAggregator`, `InrFormatter`), Component and state flows (`Carry-Forward & Archive Cutoff Algorithm`), Invariants and decisions (`AD-1`, `AD-2`, `AD-3`, `AD-4`)
