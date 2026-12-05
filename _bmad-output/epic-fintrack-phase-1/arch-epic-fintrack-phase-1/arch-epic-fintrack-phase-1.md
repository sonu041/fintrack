---
title: FinTrack Phase 1 — Epic Technical Design
template: arch-epic
label: Epic Technical Design
version: 1.0.0
status: final
created: "2026-12-02"
updated: "2026-12-02"
sources:
  - "../epic-fintrack-phase-1.md"
  - "../prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md"
  - "../ux-epic-fintrack-phase-1/EXPERIENCE.md"
  - "../ux-epic-fintrack-phase-1/DESIGN.md"
---

# FinTrack Phase 1 — Epic Technical Design

## Table of Contents
- [Context and inherited spine](#context-and-inherited-spine) — Epic links, invariants, and standalone offline posture
- [Codebase grounding](#codebase-grounding) — Greenfield Flutter workspace reality
- [Story seam contracts](#story-seam-contracts) — Shared repository, aggregator, parser, and formatter contracts
- [Data schema and migrations](#data-schema-and-migrations) — 2-table Drift SQLite schema, ER diagram, and seed rules
- [Component and state flows](#component-and-state-flows) — Reactive Drift -> Riverpod -> UI sequence and carry-forward logic
- [Invariants and decisions](#invariants-and-decisions) — Enforceable architectural contracts (`AD-1`–`AD-5`)
- [Stack](#stack) — Verified `pub.dev` dependencies
- [Spine impact and deferred](#spine-impact-and-deferred) — Deferred build-level and Phase 2+ boundaries
- [Open questions](#open-questions) — Non-blocking release items

## Context and inherited spine
- **Epic Spec:** [epic-fintrack-phase-1.md](../epic-fintrack-phase-1.md) (`R1`–`R11`, `C1`–`C5`)
- **Epic PRD:** [prd-epic-fintrack-phase-1.md](../prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md) (`KR-1`: `< 8s` Good / `< 5s` Excellent check-in latency; `KR-2`: 4+ weeks zero-spreadsheet habit + zero data-loss/crash on iOS & Android; `INV-1`–`INV-4`)
- **UX Contracts:** [`EXPERIENCE.md`](../ux-epic-fintrack-phase-1/EXPERIENCE.md) and [`DESIGN.md`](../ux-epic-fintrack-phase-1/DESIGN.md)
- **Inherited Spine:** None (standalone epic). Inline paradigm: single-process offline-first Flutter mobile app (iOS & Android), local SQLite persistence via Drift (`C1` / `INV-1`), reactive Riverpod state, zero network calls or analytics telemetry.

## Codebase grounding
- **Current Repo State:** Greenfield directory (`c:\Codebase\Flutter\fintrack`) with BMAD artifacts under `_bmad-output/` and local `flutter.bat` / `dart.bat` launchers; no `pubspec.yaml`, `lib/`, or `test/` files exist yet.
- **Bootstrap:** `S1` initializes the Flutter workspace (`flutter create`), wires the Drift database and Riverpod root scope, and establishes the deterministic domain/repository unit test baseline.

## Story seam contracts
Multiple stories (`S1`–`S4`) share these domain interfaces so UI and persistence evolve without incompatible assumptions:

| Contract | Consumers | Responsibility & Boundary |
| :--- | :--- | :--- |
| **`CategoryRepository`** | `S1`, `S2` | Reactive streams (`watchActiveCategories()`, `watchArchivedCategories()`) plus `createCategory`, `updateCategory`, `archiveCategory(id, archiveDate)`, `unarchiveCategory(id)`; enforces case-insensitive active name uniqueness (`C5`). |
| **`ValuationRepository`** | `S2`, `S3`, `S4` | Reactive streams (`watchAllEntries()`, `watchEntriesForCategory(id)`) plus `addEntry(categoryId, amount, entryDate)`, `updateEntry(id, amount, entryDate)`, `deleteEntry(id)`; rounds `amount` to 2 decimals (`AD-2`) and normalizes `entryDate` to `YYYY-MM-DD` (`AD-4`). |
| **`PortfolioAggregator`** | `S2`, `S3`, `S4` | Pure Dart stateless domain engine computing `DashboardSnapshot` (Total Worth, Liquid/Locked split, per-category latest & staleness), `List<TrendPoint>` for portfolio/category across `1M`/`3M`/`6M`/`1Y`/`All`, and `DeltaPreview` against the chronologically preceding valuation. |
| **`ExpressionEvaluator`** | `S3` | Pure Dart deterministic parser for `+`, `-`, `*`, `/` returning `EvalValid(double rounded2)` or `EvalError(empty \| malformed \| divisionByZero \| negative)`. |
| **`InrFormatter`** | `S1`, `S2`, `S3`, `S4` | Locale `en_IN` formatting helper producing Indian lakh/crore grouping (`₹12,50,000` or `₹12,50,000.50` up to 2 decimal places when fractional paise are non-zero). |

## Data schema and migrations

```mermaid
erDiagram
    CATEGORIES ||--o{ VALUATION_ENTRIES : "has entries"
    CATEGORIES {
        int id PK
        text name
        text liquidity "liquid | locked"
        text icon_key "nullable"
        text color_hex "nullable"
        text archived_date "YYYY-MM-DD nullable"
        int created_at "UTC epoch ms"
        int updated_at "UTC epoch ms"
    }
    VALUATION_ENTRIES {
        int id PK
        int category_id FK
        real amount "double >= 0.0 (2dp rounded)"
        text entry_date "YYYY-MM-DD"
        int created_at "UTC epoch ms tie-breaker"
        int updated_at "UTC epoch ms"
    }
```

- **Starter Seed (`schemaVersion = 1`):** Inside `MigrationStrategy.onCreate`, execute an atomic seed transaction inserting `Fixed Deposit` (`liquid`), `Stock` (`liquid`), `Mutual Fund` (`liquid`), and `PPF` (`locked`) when `categories` is empty (`FR-1`).
- **Constraints & Indexes:**
  - `liquidity` constrained to `'liquid' | 'locked'`.
  - `amount` constrained to `>= 0.0` (`₹0` permitted, negative blocked).
  - Composite index `idx_entries_cat_date_created` on `(category_id, entry_date, created_at)` for fast chronological carry-forward scans and Category Detail audit logs.
  - Active category uniqueness: partial unique index `CREATE UNIQUE INDEX idx_active_category_name_ci ON categories(LOWER(name)) WHERE archived_date IS NULL` enforcing case-insensitive uniqueness while allowing archived categories to share historical names if recreated.
- **Migration Safety:** `schemaVersion = 1` ships with Drift `MigrationStrategy`; Phase 2 tables (e.g., `goals`) add cleanly in `schemaVersion = 2` without altering existing `valuation_entries` rows (`INV-4`).

## Component and state flows

```mermaid
sequenceDiagram
    participant U as User (+ Sheet)
    participant E as ExpressionEvaluator
    participant R as ValuationRepository
    participant D as Drift SQLite
    participant P as Riverpod + PortfolioAggregator
    participant UI as Dashboard / Graph

    U->>E: Type "420000 + 25000" + select entry_date
    E-->>U: EvalValid(445000.0) -> Live Delta "+₹25,000 (+5.95%)"
    U->>R: Tap Save Valuation
    R->>D: INSERT valuation_entries (amount=445000.0, entry_date, created_at=now)
    D-->>P: Drift watch() stream emits updated rows
    P->>P: Carry-forward recompute (entry_date <= t, latest created_at, archive cutoff)
    P-->>UI: Emit updated Total Worth, Liquid/Locked, & TrendPoints
    UI-->>U: HapticFeedback + animated refresh (< 10ms local compute)
```

### Carry-Forward & Archive Cutoff Algorithm (`PortfolioAggregator`)
1. **Effective Category Valuation on Date $t$ (`YYYY-MM-DD`):**
   - If `category.archived_date != null && category.archived_date <= t`, category contributes `0.0` (dropped from Total Worth from its archive date onward). Calling `unarchiveCategory(id)` clears `archived_date = NULL`, restoring the category and its preserved history.
   - Otherwise, select the single entry for `category.id` with `entry_date <= t` maximizing `(entry_date, created_at)`. If none exists, contribute `0.0`.
2. **Trend Series Sampling (`computeSeries` / `computeCategorySeries`):**
   - Anchor each range (`1M`, `3M`, `6M`, `1Y`, `All`) at `windowStart` (with its carry-forward value as of `windowStart`), include every distinct `entry_date` (and `archived_date` cutoff if applicable) inside `(windowStart, today]`, and anchor at `today` so multi-year `All` graphs stay crisp and fast without generating thousands of redundant daily points.
3. **Delta Preview on Check-In (`entryDate`, `candidateAmount`):**
   - Compare `candidateAmount` against the latest entry for that category strictly preceding `(entryDate, now)` — i.e., `entry_date < entryDate` or (`entry_date == entryDate` and existing `created_at < now`). If none exists, display absolute value context only and omit percentage delta (`EXPERIENCE.md#state-patterns`).

## Invariants and decisions

### AD-1 — Typed Local Persistence with Drift (`drift` + `drift_flutter`) `[ADOPTED]`
- **Binds:** `S1`, `S2`, `S3`, `S4`.
- **Prevents:** Raw SQL string divergence across stories, missing reactive updates after check-in/edit/archive, and EOL `sqlite3_flutter_libs` linkage issues.
- **Rule:** Persist `categories` and `valuation_entries` in a single Drift SQLite database opened via `drift_flutter`; expose reactive `watch*` streams rather than manual cache invalidation.
- **Why:** Verified `KR-1` (`< 10ms` local writes/queries keep check-in well under the `5s` Excellent user loop) and `INV-1` (`100%` offline on-device storage).

### AD-2 — Double Monetary Storage with 2-Decimal Boundary Rounding `[ADOPTED]`
- **Binds:** `S1`, `S2`, `S3`, `S4`.
- **Prevents:** Unbounded floating-point noise in displayed sums and inconsistent decimal truncation across keypad evaluation vs. storage.
- **Rule:** Store `amount` as SQLite `REAL` / Dart `double`, always normalizing with `roundToPaise(double v) => (v * 100).round() / 100.0` upon expression evaluation, repository write, and portfolio summation before formatting.
- **Why:** Honors user decision for `double` storage while guaranteeing `2`-decimal (`paise`) consistency across `FR-5` and `FR-11`.

### AD-3 — Reactive Stream State via `flutter_riverpod` `[ADOPTED]`
- **Binds:** `S1`, `S2`, `S3`, `S4`.
- **Prevents:** Desynchronized Dashboard totals vs. Category Detail graphs after backdated edits, deletions, or category unarchival.
- **Rule:** Derive `dashboardSnapshotProvider`, `portfolioTrendProvider(range)`, and `categoryDetailProvider(id, range)` directly from Drift `watch` stream providers through `PortfolioAggregator`.
- **Why:** Eliminates manual event buses and makes carry-forward logic trivially unit-testable via `ProviderContainer` and pure Dart tests (`INST-3`).

### AD-4 — Calendar Date Strings (`YYYY-MM-DD`) & Archive Cutoff Rule
- **Binds:** `S1`, `S2`, `S3`, `S4`.
- **Prevents:** Timezone-offset off-by-one bugs shifting a check-in across midnight or misordering historical entries vs. `archived_date`.
- **Rule:** Store `entry_date` and `archived_date` as normalized local calendar strings (`YYYY-MM-DD`), while `created_at` uses UTC epoch milliseconds as the tie-breaker for multiple check-ins on the same `entry_date`. Categories with `archived_date <= t` are excluded on date `t` (`INV-3`, `INV-4`).

### AD-5 — Pure-Dart Inline Arithmetic Parser & `fl_chart` Visualization
- **Binds:** `S3`, `S4`.
- **Prevents:** Third-party expression-eval vulnerabilities/dependencies and inconsistent touch tooltip behavior across Dashboard and Category Detail charts.
- **Rule:** Implement a pure-Dart recursive-descent arithmetic evaluator (`+`, `-`, `*`, `/`, standard precedence, explicit division-by-zero/negative guards) and wrap `fl_chart` in one shared `ValuationTrendChart` widget parameterized by `List<TrendPoint>` and time-range pills (`1M`, `3M`, `6M`, `1Y`, `All`).

## Stack
Verified `pub.dev` dependencies (`sqlite3_flutter_libs` intentionally omitted as EOL; `drift_flutter` handles native SQLite):

| Name | Version | Role |
| :--- | :--- | :--- |
| `flutter` | SDK (stable) | Cross-platform iOS & Android UI runtime |
| `drift` | `^2.35.3` | Typed SQLite ORM, migrations, and reactive streams |
| `drift_flutter` | `^0.3.0` | Cross-platform native SQLite opener for Drift |
| `flutter_riverpod` | `^3.5.0` | Reactive state management & DI over Drift streams |
| `fl_chart` | `^1.3.2` | Interactive actual-valuation line charts & touch tooltips |
| `intl` | `^0.20.3` | `en_IN` Indian lakh/crore number & date formatting |
| `drift_dev` (dev) | `^2.35.3` | Compile-time Drift code generation |
| `build_runner` (dev) | `^2.4.15` | Dart build runner for Drift table generation |

## Spine impact and deferred
- **Parent Spine Impact:** None (standalone epic).
- **Deferred to `bmad-build`:** Concrete directory layout (`lib/core/`, `lib/features/`), Riverpod provider file split, exact `fl_chart` axis tick density/colors from `DESIGN.md`, `flutter create` organization/bundle identifiers.
- **Deferred to Phase 2+:** `goals` table, Goal-vs-Actual / Expected-vs-Actual chart series, and `.fintrack` / JSON-CSV export-import serializers.

## Open questions
- **OQ-2 (Carried from PRD):** Select OSS license and iOS/Android store bundle IDs before store submission (Owner: User; non-blocking for `S1`–`S4`).
