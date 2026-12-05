---
title: FinTrack — Product Intent Doc
source: ideas.md
status: approved-intent
date: 2026-12-02
---

# FinTrack — Product Intent Doc

## 1. Product Identity & Goal
- **Product**: FinTrack — an offline-first, privacy-first personal financial asset and wealth tracker built with Flutter.
- **Distribution**: Launchable as an App Store / Play Store product and open-source showcase.
- **Scope Boundary**: Explicitly **NOT** a daily expense or budget tracker; focused exclusively on categorized financial asset portfolio tracking, wealth breakdown, and actual valuation growth over time.

## 2. Core Phase 1 MVP Decisions & Mechanics
- **Home Dashboard**: Opens directly to **Total Net Worth** with a category-by-category breakdown (category cards), surfacing **Liquid vs. Locked** wealth splits from category metadata.
- **Dynamic DB-Backed Categories**: User-defined asset categories (e.g., Fixed Deposit, Stock, Mutual Fund, PPF) persisted in a local category table rather than hardcoded. **Liquidity (`Liquid` / `Locked`)** is a first-class category attribute captured at category creation (e.g., FD = `Liquid`, PPF = `Locked`).
- **Flat Category-Level Manual Check-In**:
  - Inline `+` add/update action directly on each category card.
  - User checks external sources and enters the **current total valuation** (not delta), manually combining multi-source holdings (e.g., multiple bank accounts) into a single flat category entry.
- **Historical & Editable Valuation Log**:
  - Every check-in persists a timestamped valuation entry (`valuation`, `entry_date`) to power trend graphs.
  - `entry_date` defaults to today and is editable, enabling backdated historical record insertion.
  - Users can **edit/correct or delete** erroneous entries in a category's valuation log.
- **Live Check-In Feedback & Animation**:
  - Live delta and percentage preview while typing a new valuation (e.g., `+₹12,500 / +4.2% since last check-in`).
  - Haptic feedback on save paired with animated Total Worth and trend graph updates.
- **Actual Valuation Trend Graphs**: Interactive graphs displaying **actual** historical asset and Total Net Worth valuation curves only.

## 3. Core Synthesis & Data Invariants
- **Minimal Local Data Model**: Offline-first local database anchored on two core entities:
  1. **Dynamic Categories**: user-defined name and `Liquid` / `Locked` attribute.
  2. **Timestamped Valuation Entries**: category reference, absolute `valuation`, and `entry_date`.
- **Asynchronous Staggered Check-Ins**: Users do not need to update every category on the same day.
- **Carry-Forward Time-Series Invariant**: Total Net Worth and portfolio trend curves carry forward each category's last-known valuation (as of each point in time) so staggered, asynchronous category updates always produce a continuous, accurate Total Worth timeline.

## 4. Explicitly Deferred to Phase 2+
- **Financial Goals Module**: Kept strictly separate from asset categories; asset modeling and tracking must remain clean and decoupled before adding goals.
- **Projected & Goal Graph Overlays**: Expected/Ideal trend lines and Goal-vs-Actual graph overlays.
- **Export / Import Backup**: Portable backup export/import for device transfer.
