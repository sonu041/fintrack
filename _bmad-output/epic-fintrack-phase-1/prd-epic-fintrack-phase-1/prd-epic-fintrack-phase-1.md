---
title: FinTrack Phase 1 — Asset & Valuation Core
template: prd-epic
label: Epic PRD
version: 1.1.0
status: final
created: "2026-12-02"
updated: "2026-12-02"
sources:
  - "../../brainstorm-fintrack-personal-app/brainstorm-fintrack-personal-app.md"
  - "../../brainstorm-fintrack-personal-app/phase-1-blueprint.md"
---

# FinTrack Phase 1 — Asset & Valuation Core

## Table of Contents
- [Context](#context) — Problem, non-goals, key results, invariants, and nouns
- [Journeys and flows](#journeys-and-flows) — End-to-end user journeys and navigation flow
- [Requirements](#requirements) — Numbered functional requirements (`FR-1`–`FR-13`)
- [Rules, edge cases and failure modes](#rules-edge-cases-and-failure-modes) — Validation, archival, and time-series edge rules
- [Instrumentation](#instrumentation) — Local measures and release verification signals (`INST-1`–`INST-3`)
- [Product specifics](#product-specifics) — Consumer Flutter mobile, privacy posture, and open-source hygiene
- [Chunky story slice map](#chunky-story-slice-map) — Journey-shaped stories (`S1`–`S4`) and 100% coverage matrix
- [Open questions](#open-questions) — Deferred Phase 2+ items and launch questions

## Context
- **Problem & User:** Solo individuals tracking personal financial assets across scattered external sources (bank FDs, stocks, mutual funds, PPF) lack a calm, 100% offline-first, privacy-first mobile tool to capture periodic total valuations in `INR (₹)` and track actual wealth growth without daily expense-tracking noise or bank-account linking.
- **Distribution Stakes:** Built for daily personal use, public launch (iOS App Store & Google Play Store), and open-source showcase.
- **Explicit Non-Goals (Out for Phase 1):**
  - Daily expense or cashflow/budget tracking.
  - Financial Goals module (deferred to Phase 2+, strictly decoupled from asset categories).
  - Expected/Ideal trend lines and Goal-vs-Actual graph overlays (Phase 1 graphs show actual valuation trends only).
  - Export/Import device-transfer backup (deferred to Phase 2+).
- **Key Results & Bands:**
  - **KR-1 — Check-in speed:** Time from opening FinTrack to saving a category valuation check-in (`Passable: < 12s`, `Good: < 8s`, `Excellent: < 5s`; measured via local timing benchmark during personal dogfooding).
  - **KR-2 — Habit & launch quality:** Sustained weekly/bi-weekly check-ins across personal portfolio (`Passable: 2 weeks`, `Good: 4 weeks`, `Excellent: 8+ weeks` with zero spreadsheet fallback) and zero local data-loss or crash defects across iOS & Android release builds.
- **Core Invariants:**
  - **INV-1 — Offline-first & zero-server privacy:** All category and valuation data lives strictly on-device with no account login, cloud sync, or analytics telemetry.
  - **INV-2 — Category-level absolute check-ins:** Users enter current total category valuation in `INR (₹)` (not deltas), preserving full timestamped logs (including multiple entries on the same date).
  - **INV-3 — Carry-forward continuity:** Portfolio Total Worth and `Liquid` vs. `Locked` curves on any date $t$ reflect each category's latest entry (`entry_date <= t`, tie-broken by latest creation timestamp) while honoring archive cutoffs.
  - **INV-4 — Non-destructive archival:** Deleting a category archives it instead of erasing historical valuation records; archived categories drop out of current Dashboard Total Worth from the archive date onward and can be unarchived later.
- **Core Nouns & Systems:** Dynamic Category (`name`, `Liquid` | `Locked`, optional `icon`/`color`, `archived_at`), Valuation Entry (`category`, `amount_inr`, `entry_date`, `created_at`), Home Dashboard, Inline Check-in Sheet, Actual Valuation Trend Graph, Local On-Device Store.

## Journeys and flows
- **UJ-1 — First-Launch Starter Portfolio:** User installs and opens FinTrack for the first time; the app pre-seeds editable starter asset categories (`Fixed Deposit` [Liquid], `Stock` [Liquid], `Mutual Fund` [Liquid], `PPF` [Locked]) formatted in `INR (₹)` using Indian lakh/crore grouping so the dashboard is immediately clear and ready for check-in (`FR-1`, `FR-2`, `FR-11`).
- **UJ-2 — Instant Wealth Snapshot on Open:** User opens FinTrack directly to the Home Dashboard showing Total Net Worth (`₹`), `Liquid` vs. `Locked` wealth split, the interactive actual Total Worth trend graph (`1M`, `3M`, `6M`, `1Y`, `All`), and active category cards with latest valuation and staleness indicators (`FR-3`, `FR-4`, `FR-10`, `FR-11`).
- **UJ-3 — Inline `+` Valuation Check-In (Today or Historical):** User taps `+` on an active category card, sees the previous valuation for context, enters the current total (using optional inline math) while viewing a real-time delta and percentage preview, optionally edits `entry_date` (default today) to backfill historical data, and saves with haptic feedback and animated dashboard/graph updates; multiple entries on the same date are preserved with timestamps (`FR-5`, `FR-6`, `FR-7`, `FR-8`).
- **UJ-4 — Category Audit & Entry Correction:** User taps a category card to view its actual valuation trend graph (`1M`, `3M`, `6M`, `1Y`, `All`) and reverse-chronological timestamped entry log, then edits (`amount`, `entry_date`) or deletes an erroneous entry, immediately recalculating Dashboard totals and trend curves (`FR-9`, `FR-10`).
- **UJ-5 — Dynamic Category Creation, Archival & Unarchival:** User opens Category Management to create or edit custom asset categories (`name`, `Liquid`/`Locked`, optional `icon`/`color`), archive an unused category (removing it from current Dashboard Total Worth while keeping its history intact up to the archive date), or view and unarchive an archived category (`FR-2`, `FR-12`, `FR-13`).

```mermaid
flowchart LR
    A[Home Dashboard: Total Worth + Liquid/Locked + Trend Graph] -->|Tap '+' on Category Card| B[Inline Check-in Sheet: Prev Value + Math + Live Delta/% + Date]
    B -->|Save with Haptic Feedback| A
    A -->|Tap Category Card| C[Category Detail: Actual Trend Graph + Timestamped Audit Log]
    C -->|Edit / Delete Entry| C
    A -->|Manage Categories| D[Category Manager: Create / Edit / Archive / Unarchive]
```

## Requirements
### Category Management
- **FR-1 — Pre-seeded starter portfolio:** On first launch when no categories exist, FinTrack pre-seeds editable starter asset categories (`Fixed Deposit` [Liquid], `Stock` [Liquid], `Mutual Fund` [Liquid], `PPF` [Locked]) so the user can begin checking in immediately or customize them.
- **FR-2 — Dynamic category configuration:** User can create and edit custom asset categories persisted locally with required `name`, required `liquidity` (`Liquid` or `Locked` captured at creation), and optional visual metadata (`icon`, `color`).
- **FR-12 — Non-destructive category archival:** User can archive any active category; archived categories immediately disappear from active Dashboard cards and current Total Worth while preserving all historical valuation entries intact.
- **FR-13 — View and unarchive categories:** User can inspect archived categories inside Category Management and unarchive any category to restore it to the active Dashboard with its full preserved valuation history.

### Dashboard & Valuation Check-In
- **FR-3 — Total Worth & Liquidity Dashboard:** Opening FinTrack displays current Total Net Worth in `INR (₹)`, `Liquid` vs. `Locked` breakdown, and active category cards showing each category's latest valuation and staleness indicator (e.g., `21d ago` or `No entries yet`).
- **FR-4 — Carry-forward portfolio aggregation:** FinTrack computes portfolio Total Worth and `Liquid`/`Locked` totals for any date $t$ by summing each category's latest valuation entry where `entry_date <= t` (tie-broken by latest creation timestamp), excluding categories archived on or before $t$ while retaining their pre-archive historical values.
- **FR-5 — Inline `+` absolute valuation check-in:** Tapping `+` on an active category card opens a check-in sheet showing the previous valuation for context, accepting a new total value (evaluating inline `+`, `-`, `*`, `/` arithmetic safely up to 2 decimal places), and recording a new timestamped entry without mutating older entries.
- **FR-6 — Editable date with historical backfill:** The check-in sheet defaults `entry_date` to today, allows selecting any past date to insert historical records, blocks future dates, and keeps multiple check-ins on the same date distinct via creation timestamps.
- **FR-7 — Live delta & percentage preview:** As the user enters a valid valuation in the check-in sheet, FinTrack displays a real-time absolute and percentage delta relative to the chronologically preceding valuation for that category (e.g., `+₹12,500 · +4.2%`).
- **FR-8 — Haptic save & animated refresh:** Saving a check-in triggers tactile haptic feedback and immediately updates and animates the Dashboard Total Net Worth, category card value, and trend graph without requiring a manual reload.

### Trend Graphs & Audit Log
- **FR-9 — Timestamped entry correction & deletion:** In Category Detail, user can inspect all logged entries in reverse chronological order and edit (`amount`, `entry_date`) or delete any erroneous entry with immediate recalculation of totals and trend graphs.
- **FR-10 — Actual valuation trend graphs:** FinTrack renders actual-only valuation trend graphs with `1M`, `3M`, `6M`, `1Y`, and `All` time-range selectors on both the Home Dashboard (Total Worth) and Category Detail screens; touching or scrubbing along the curve displays the exact date and `INR (₹)` valuation at that point.
- **FR-11 — Offline local persistence & INR formatting:** FinTrack persists all data strictly on-device with zero network calls and formats all monetary amounts in `INR (₹)` with up to 2 decimal places using Indian lakh/crore grouping (e.g., `₹12,50,000` or `₹12,50,000.50`).

## Rules, edge cases and failure modes
| Case | Product Behavior |
| :--- | :--- |
| **Same-date multiple check-ins** | Both entries are persisted with distinct creation timestamps; the most recently created entry on that `entry_date` serves as the effective valuation at that date. |
| **Backdated historical entry inserted** | Entry is ordered chronologically by `entry_date` (tie-broken by creation timestamp); Total Worth and category curves recompute carry-forward points from that date onward. |
| **Archived & unarchived category** | Archiving drops the category from active Dashboard cards and current Total Worth from its archive date onward while preserving pre-archive historical values in past portfolio graphs. Unarchiving clears the archive state and restores the category to the active Dashboard with its full history. |
| **Category with zero entries** | Displays `₹0` with a `"No entries yet"` pill on Dashboard; live delta preview omits percentage delta when no prior valuation exists. |
| **Zero or invalid valuation input** | `₹0` is permitted (e.g., emptied or zeroed account) and evaluated values round to 2 decimal places (paise); empty, malformed math expressions, division by zero, or negative values (`< 0`) disable Save with inline validation guidance. |
| **Future `entry_date` selected** | Disallowed in the date picker since Phase 1 tracks actual captured valuations only. |
| **Erroneous entry edited or deleted** | Updating an entry's valuation/date or deleting it (with confirmation) immediately updates current category value, staleness pill, and carry-forward graph series. |
| **Duplicate category name** | Block duplicate active category names (case-insensitive) with a clear inline warning to avoid Dashboard ambiguity. |

## Instrumentation
Because FinTrack maintains strict zero-server privacy (`INV-1`), verification uses local benchmarks and structured release checks rather than cloud telemetry:
- **INST-1 — Check-in latency benchmark (`KR-1`):** Local timed walkthrough test measuring cold/warm launch to saved check-in across target devices; verified by the builder before release (`Good < 8s`, `Excellent < 5s`).
- **INST-2 — Dogfooding habit & parity check (`KR-2`):** Personal 4-week check-in log audit confirming consistent weekly/bi-weekly updates across all active categories with zero external spreadsheet fallback.
- **INST-3 — Store & offline regression suite (`KR-2`):** Automated tests covering carry-forward math, backdating, same-day tie-breaking, archive/unarchive cutoffs, and `₹` lakh/crore formatting, plus airplane-mode smoke testing on iOS & Android release builds before store submission.

## Product specifics
### Consumer Mobile Product (Flutter)
- **Platforms:** iOS (App Store) and Android (Google Play Store) built from a single Flutter codebase.
- **Tone & Interaction:** Calm, high-trust personal wealth ledger — zero guilt-inducing expense alerts, tactile haptics on save, clean typography aligned for tabular `INR (₹)` numbers.
- **Information Architecture:** Four focused surfaces: **Home Dashboard** -> **Inline `+` Check-in Sheet** -> **Category Detail (Graph + Audit Log)** -> **Category Management (Active & Archived)**.
- **Monetization & Privacy:** 100% free, ad-free, tracker-free, account-free local storage; open-source showcase repository with clean documentation and permissive licensing.

## Chunky story slice map
- **S1 — Starter Portfolio & Dynamic Category Management (`UJ-1`, `UJ-5`):** Pre-seed editable `INR (₹)` starter categories on first launch and support local dynamic creation, editing (`name`, `Liquid`/`Locked`, optional `icon`/`color`), non-destructive archival, and unarchival.
- **S2 — Home Dashboard & Carry-Forward Net Worth (`UJ-2`):** Render Total Net Worth in Indian lakh/crore `INR (₹)` format, `Liquid` vs. `Locked` wealth split, active category cards with staleness indicators, and accurate carry-forward valuation math across staggered and archived history.
- **S3 — Inline `+` Check-In with Live Delta & Backdating (`UJ-3`):** Implement the inline `+` check-in sheet with previous-value context, inline arithmetic evaluation, real-time delta & `%` preview, editable `entry_date` (today default, backdating allowed, future blocked, same-day timestamps kept), haptic save, and animated dashboard refresh.
- **S4 — Actual Valuation Trend Graphs & Category Audit Log (`UJ-2`, `UJ-4`):** Deliver interactive actual-only valuation trend graphs (`1M`, `3M`, `6M`, `1Y`, `All`) on Dashboard and Category Detail, full timestamped entry edit/delete correction, and release-readiness verification (`INST-1`–`INST-3`).

### 100% FR & Instrumentation Coverage Matrix

| Requirement / Measure | Description | Owning Story |
| :--- | :--- | :--- |
| `FR-1` | Pre-seeded starter portfolio | `S1` |
| `FR-2` | Dynamic category configuration | `S1` |
| `FR-3` | Total Worth & Liquidity Dashboard | `S2` |
| `FR-4` | Carry-forward portfolio aggregation | `S2` |
| `FR-5` | Inline `+` absolute valuation check-in | `S3` |
| `FR-6` | Editable date with historical backfill | `S3` |
| `FR-7` | Live delta & percentage preview | `S3` |
| `FR-8` | Haptic save & animated refresh | `S3` |
| `FR-9` | Timestamped entry correction & deletion | `S4` |
| `FR-10` | Actual valuation trend graphs (`1M`/`3M`/`6M`/`1Y`/`All`) | `S4` |
| `FR-11` | Offline local persistence & `INR (₹)` formatting | `S1`, `S2` |
| `FR-12` | Non-destructive category archival | `S1` |
| `FR-13` | View and unarchive categories | `S1` |
| `INST-1` | Check-in latency benchmark | `S3` |
| `INST-2` | Dogfooding habit & parity check | `S4` |
| `INST-3` | Store & offline regression suite | `S4` |

## Open questions
- **OQ-1 — Deferred Phase 2+ Capabilities:** Financial Goals module (strictly separate from asset categories), Expected/Ideal & Goal-vs-Actual graph overlays, and Export/Import device-transfer backup (Owner: Product/User; Revisit: Phase 2 kickoff; Blocks: None in Phase 1).
- **OQ-2 — Open-Source License & Store Listing Metadata:** Select OSS license (e.g., MIT/Apache-2.0) and app icon/store privacy declaration text (Owner: User; Needed: Before public GitHub/store submission; Blocks: Store release only, none of `FR-1`–`FR-13`).
