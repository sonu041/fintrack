---
id: 1
type: story
title: "Starter Portfolio & Dynamic Category Management"
parent: epic-fintrack-phase-1
covers: [R1, R2, R3]
after: []
refined: true
hitl: false
risk: low
---

# Starter Portfolio & Dynamic Category Management

## Description

Bootstraps the offline-first Flutter application, local Drift SQLite persistence, `CategoryRepository`, and `InrFormatter` foundation so solo users can start immediately with pre-seeded editable starter categories in `INR (₹)`. Delivers full dynamic creation, editing, non-destructive archival, and unarchival of `Liquid`/`Locked` categories inside Category Management without losing historical valuation records.

## Requirements

1. **First-launch starter portfolio seeding** (R1 / FR-1, R3 / FR-11)
   **Given** FinTrack launches on a device with an empty local category database
   **When** the initial startup finishes without network access
   **Then** four editable starter categories exist locally (`Fixed Deposit` as `Liquid`, `Stock` as `Liquid`, `Mutual Fund` as `Liquid`, and `PPF` as `Locked`)
   **And** monetary formatting renders Indian lakh/crore `INR (₹)` grouping up to 2 decimal places (`₹12,50,000` or `₹12,50,000.50`) using tabular numerals.

2. **Dynamic category creation and editing** (R1 / FR-2)
   **Given** the user is in Category Management
   **When** they create a new category with name `"Sovereign Gold"`, liquidity `Locked`, and optional icon/color, or edit a starter category's name, liquidity, or visual styling
   **Then** the saved category appears in the active categories list immediately and persists offline across app restarts.

3. **Duplicate active category name rejection** (R1 / FR-2)
   **Given** an active category named `"Fixed Deposit"` already exists
   **When** the user attempts to create or rename another active category to `"fixed deposit"` (case-insensitive)
   **Then** saving is blocked with clear inline guidance and no duplicate active category is created.

4. **Non-destructive category archival** (R2 / FR-12)
   **Given** an active category has historical valuation entries
   **When** the user archives that category from Category Management and confirms the prompt (`"Archive removes it from Dashboard; history stays safe."`)
   **Then** the category leaves the active list with its archive date recorded
   **And** all of its historical valuation entries remain intact in local storage.

5. **Viewing and unarchiving archived categories** (R2 / FR-13)
   **Given** one or more categories are archived in Category Management
   **When** the user opens the Archived Categories section and taps `Unarchive` on a category
   **Then** its archive state clears and it returns to the active categories list with its full preserved history (unless an active category already uses the same name case-insensitively, in which case unarchiving warns and asks to rename first)
   **And** an active category with the same name as an archived category does not block creating a fresh category unless both are active simultaneously.

6. **Strict offline persistence** (R3 / FR-11)
   **Given** the device is in airplane mode with zero network connectivity
   **When** the user creates, edits, archives, unarchives, and restarts the app
   **Then** all category operations complete locally with zero network requests, account prompts, or error banners.

## Boundaries

- Must not add daily expense/cashflow tracking, Financial Goals, or Export/Import backup flows.
- Must not hardcode categories outside the database seed migration (`FR-1`); all categories must remain editable and archivable.
- Must not delete historical valuation entries when a category is archived (`INV-4`).

## References

- parent — _bmad-output/epic-fintrack-phase-1/epic-fintrack-phase-1.md, Requirements (`R1`, `R2`, `R3`), Constraints (`C1`, `C4`, `C5`, `C6`, `C7`)
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md, Colors, Typography, Shapes, Components
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#component-patterns
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md#accessibility-floor
- design — _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/mockups/key-fintrack-flow.html, Category Manager
- architecture — _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md, Story seam contracts (`CategoryRepository`, `InrFormatter`), Data schema and migrations, Invariants and decisions (`AD-1`, `AD-2`, `AD-3`, `AD-4`)
