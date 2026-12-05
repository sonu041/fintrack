---
title: 'Starter Portfolio & Dynamic Category Management'
type: feature
ticket: '1'
created: '2026-12-02'
status: built
baseline_revision: NO_VCS
route: full
route_source: auto
risk: low
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md
  - _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md
  - _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** FinTrack is currently a greenfield directory with no Flutter application, local SQLite persistence, Indian Rupee formatting, or dynamic category management screens yet.

**Approach:** Bootstrap the offline-first Flutter project with Drift SQLite, Riverpod root state, `InrFormatter`, Quiet Sovereign Ledger light/dark theming, and the Category Manager feature so launch pre-seeds 4 editable starter categories (`Fixed Deposit`, `Stock`, `Mutual Fund`, `PPF`) and supports creating, editing, archiving, and unarchiving categories locally.

## Boundaries & Constraints

**Always:**
- Persist 100% locally using `drift` (`^2.35.3`) + `drift_flutter` (`^0.3.0`) and `flutter_riverpod` (`^3.5.0`) with zero network calls, accounts, or telemetry (`INV-1`).
- Seed `Fixed Deposit` (liquid), `Stock` (liquid), `Mutual Fund` (liquid), and `PPF` (locked) inside `MigrationStrategy.onCreate` only when `categories` is empty (`FR-1`).
- Enforce case-insensitive trimmed active category name uniqueness via both repository validation and SQLite partial unique index (`archived_date IS NULL`).
- Format `INR (₹)` values with Indian lakh/crore grouping up to 2 decimal places (`roundToPaise`), and `FontFeature.tabularFigures()` on numeric displays (`FR-11`, `AD-2`).
- Keep tap targets `>= 48x48dp` and support light/dark `DESIGN.md` tokens (`C6`).

**Never:**
- Implement Story 2 (`2`: carry-forward net worth hero card, Liquid/Locked bar, staleness badges), Story 3 (`3`: inline `+` check-in keypad & `ExpressionEvaluator`), or Story 4 (`4`: `fl_chart` trend graphs & valuation audit log UI).
- Add daily expenses, Financial Goals, Expected/Ideal overlays, Export/Import, hardcoded non-DB categories, or `sqlite3_flutter_libs`.
- Delete `valuation_entries` rows when archiving a category (`INV-4`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
| :--- | :--- | :--- | :--- |
| Empty DB first launch | Fresh SQLite DB, offline | Atomic seed inserts 4 starter categories (`Fixed Deposit`, `Stock`, `Mutual Fund`, `PPF`); active list shows all 4 | Rollback transaction on SQL failure |
| `InrFormatter` formatting | `0`, `1250000`, `1250000.5`, `-25000.005` | `₹0`, `₹12,50,000`, `₹12,50,000.50`, `-₹25,000.01` (`+` prefix when `withPlus: true`) | NaN/infinite clamped or rejected |
| Create / edit category | `"Sovereign Gold"`, `locked`, icon/color | Trims name, persists `created_at`/`updated_at`, emits via `watchActiveCategories()` | Inline validation if name empty |
| Duplicate active name | Active `"Fixed Deposit"`; save `" fixed deposit "` | Rejected before/on DB insert; active rows unchanged | Show inline duplicate-name guidance |
| Archive category | Active category with historical `valuation_entries` | Prompt `"Archive removes it from Dashboard; history stays safe."` -> sets `archived_date = YYYY-MM-DD`; entries untouched | Cancel keeps category active |
| Unarchive & name reuse | Archived category + unarchive tap | Clears `archived_date` when no active CI match; archived name does NOT block creating new active category | Warn inline and prompt rename on active collision |

</frozen-after-approval>

## Code Map

- Scaffolded Flutter project (`flutter create . --org com.fintrack --project-name fintrack`) with `pubspec.yaml` updated & resolved (`material_ui: ^1.1.0`, `drift 2.35.4`, `drift_flutter 0.3.1`, `flutter_riverpod 3.5.0`, `fl_chart 1.3.2`, `intl 0.20.3`, `drift_dev 2.35.3`, `build_runner 2.17.1`); Flutter `3.50.1` / Dart `3.14.0` installed at `C:\Software\flutter\bin\flutter.bat` and `C:\Software\flutter\bin\dart.bat`.
- Note on toolchain execution: Flutter 3.50.1 deprecates `package:flutter/material.dart` in favor of `package:material_ui/material_ui.dart` (`material_ui: ^1.1.0`), so UI/theme/test files import `package:material_ui/material_ui.dart` for clean `flutter analyze`. Never invoke `flutter.bat` or `dart.bat` with default sandbox (`BypassSandbox: false`) — `shared.bat` spins infinitely on `C:\Software\flutter\bin\cache\flutter.bat.lock` and `Pub\Cache` is outside sandbox; always pass `BypassSandbox: true` when running `C:\Software\flutter\bin\dart.bat run build_runner ...`, `C:\Software\flutter\bin\flutter.bat analyze`, or `C:\Software\flutter\bin\flutter.bat test`.
- Target files to create / replace:
  - `pubspec.yaml` -- app manifest pinning `drift`, `drift_flutter`, `flutter_riverpod`, `fl_chart`, `intl`, `drift_dev`, `build_runner`
  - `lib/core/theme/app_theme.dart` -- Quiet Sovereign Ledger light/dark `ThemeData` and semantic `ThemeExtension` tokens
  - `lib/core/utils/currency_utils.dart` -- `roundToPaise` (`AD-2`) and `InrFormatter` (`en_IN` up to 2 decimals)
  - `lib/core/utils/date_utils.dart` -- local `YYYY-MM-DD` formatting (`AD-4`)
  - `lib/data/db/tables.dart` -- `Categories` & `ValuationEntries` Drift table definitions (`LiquidityType` enum)
  - `lib/data/db/app_database.dart` + `.g.dart` -- Drift DB (`schemaVersion = 1`), partial/composite indexes, `onCreate` starter seed
  - `lib/data/repositories/category_repository.dart` -- `CategoryRepository`, `CategoryWithEntryCount`, domain exceptions, Riverpod providers
  - `lib/features/categories/category_visuals.dart` -- curated color swatches & optional icon registry
  - `lib/features/categories/category_manager_screen.dart` & `lib/features/categories/category_form_sheet.dart` -- Active/Archived sections, Create/Edit sheet, inline Archive prompt, Unarchive flow
  - `lib/features/dashboard/dashboard_screen.dart` & `lib/main.dart` -- `ProviderScope` app root + lightweight Story 1 Dashboard landing with `Manage` navigation and active category preview
  - `test/core/inr_formatter_test.dart`, `test/data/category_repository_test.dart`, `test/features/categories/category_manager_widget_test.dart` -- automated unit & widget coverage

## Tasks & Acceptance

**Execution:**
- [x] `pubspec.yaml` & `flutter create . --org com.fintrack --project-name fintrack` -- scaffold Android/iOS Flutter app and pin `AD-1`–`AD-5` dependencies (`flutter_riverpod: ^3.5.0`, `drift: ^2.35.3`, `drift_flutter: ^0.3.0`, `fl_chart: ^1.3.2`, `intl: ^0.20.3`, `drift_dev: ^2.35.3`, `build_runner: ^2.4.15`) -- establishes buildable cross-platform mobile baseline.
- [x] `lib/core/utils/currency_utils.dart` & `lib/core/utils/date_utils.dart` -- implement `roundToPaise`, `InrFormatter` (`en_IN` lakh/crore grouping, strips `.00`, retains `.50`), and local `YYYY-MM-DD` date helper -- centralizes `AD-2`, `AD-4`, and `FR-11` formatting.
- [x] `lib/data/db/tables.dart` & `lib/data/db/app_database.dart` -- define `Categories` (`id`, `name`, `liquidity`, `icon_key`, `color_hex`, `archived_date`, `created_at`, `updated_at`) and `ValuationEntries` (`id`, `category_id` FK `RESTRICT`, `amount >= 0.0`, `entry_date`, `created_at`, `updated_at`), create `idx_entries_cat_date_created` and `idx_active_category_name_ci` (`WHERE archived_date IS NULL`), run `dart run build_runner build --delete-conflicting-outputs`, and seed 4 starter categories in `onCreate` -- builds `AD-1` schema seam for Stories 1–4.
- [x] `lib/data/repositories/category_repository.dart` -- implement `watchActiveCategories()`, `watchArchivedCategories()`, `createCategory`, `updateCategory`, `archiveCategory`, `unarchiveCategory` (plus entry counts per category) with typed duplicate-name & unarchive-collision errors and Riverpod providers (`appDatabaseProvider`, `categoryRepositoryProvider`, `activeCategoriesProvider`, `archivedCategoriesProvider`) -- enforces `FR-2`, `FR-12`, `FR-13`, `C5`.
- [x] `lib/core/theme/app_theme.dart`, `lib/features/categories/*`, `lib/features/dashboard/dashboard_screen.dart`, `lib/main.dart` -- build Quiet Sovereign Ledger light/dark themes, Category Manager (Active list with entry counts, Edit/Archive actions, `"Archive removes it from Dashboard; history stays safe."` inline confirmation, Archived list with `Unarchive` + collision prompt, Create/Edit sheet with `Liquid`/`Locked` segmented toggle and color/icon picker), and minimal launch Dashboard with `Manage` entry point -- satisfies Story 1 UX without implementing Stories 2–4.
- [x] `test/...` -- add pure/in-memory Drift unit tests for starter seed, `InrFormatter`, create/edit, CI duplicate rejection, non-destructive archive (verifying preserved `ValuationEntries`), unarchive & collision, plus widget tests for Category Manager interactions and theme contrast -- verifies all 6 Story 1 ACs and I/O Matrix rows.

**Acceptance Criteria:**
- Given an empty local database offline, when FinTrack starts, then 4 editable starter categories (`Fixed Deposit` [Liquid], `Stock` [Liquid], `Mutual Fund` [Liquid], `PPF` [Locked]) exist and amounts render in `en_IN` `INR (₹)` with tabular numerals.
- Given Category Manager, when creating `"Sovereign Gold"` (`Locked`) or editing a starter category, then changes appear immediately via Drift streams and survive app restart offline.
- Given Category Manager with active/archived entries, when performing all CRUD/archive/unarchive flows without network access, then zero network requests or error banners occur and all historical `valuation_entries` remain preserved.

## Implementation Notes

- Implemented Story 1 across `pubspec.yaml`, `lib/core/` (`app_theme.dart`, `currency_utils.dart`, `date_utils.dart`), `lib/data/` (`tables.dart`, `app_database.dart`, `app_database.g.dart`, `category_repository.dart`), `lib/features/` (`dashboard_screen.dart`, `categories/category_visuals.dart`, `categories/category_form_sheet.dart`, `categories/category_manager_screen.dart`), `lib/main.dart`, and `test/` (`inr_formatter_test.dart`, `category_repository_test.dart`, `category_manager_widget_test.dart`, `widget_test.dart`).
- Added `material_ui: ^1.1.0` alongside `package:material_ui/material_ui.dart` imports so Flutter 3.50.1 `flutter analyze` passes cleanly (`No issues found!`) instead of warning on deprecated `flutter/material.dart`.
- Verified `dart run build_runner build --delete-conflicting-outputs` (exit `0`), `flutter analyze` (`No issues found!`, exit `0`), and `flutter test -r expanded` (`+20: All tests passed!`, exit `0`). Workspace has no VCS (`NO_VCS`); physical iOS/Android smoke tests run in Story 4.

## Plan Change Log

## Review Triage Log

- **Pass 1 (`quick`):** `0` high / `0` medium / `0` low / `0` false / `0` maybe-false — Quick Code Reviewer (`d62c00a5-ee81-4bf1-bb53-7d46685409d5`) inspected the staged diff (`17` files) against `{plan_file}`, `DESIGN.md`, `EXPERIENCE.md`, and `arch-epic-fintrack-phase-1.md` and reported zero findings.

## Design Notes

- **SQLite Constraints & Indexes (`app_database.dart`):** Execute raw `customStatement` inside `onCreate` (and `PRAGMA foreign_keys = ON` in `beforeOpen`) for the partial unique index `CREATE UNIQUE INDEX IF NOT EXISTS idx_active_category_name_ci ON categories(LOWER(name)) WHERE archived_date IS NULL` and `CREATE INDEX IF NOT EXISTS idx_entries_cat_date_created ON valuation_entries(category_id, entry_date, created_at)` so SQLite itself backs repository CI duplicate checks while permitting same-named historical archived categories.
- **Visual Consistency (`category_visuals.dart`):** Provide the 6 calm ledger swatches from the UX prototype (`#0F766E`, `#1D4ED8`, `#0E7490`, `#B45309`, `#6D28D9`, `#334155`) plus optional subtle Material icons (`account_balance`, `trending_up`, `pie_chart`, `lock`, `savings`, `diamond`) so category dots/icons stay tasteful without badge clutter.
- **Story Boundary:** Home Dashboard in Story 1 only provides the scaffolded landing app bar (`FinTrack` + `Manage` button) and simple starter list/launch banner so Story 2 cleanly drops in the Hero Worth Card, carry-forward `PortfolioAggregator`, and Liquid/Locked bar.

## Verification

**Commands:**
- `flutter analyze` -- expected: zero errors and zero warnings across `lib/` and `test/`.
- `flutter test` -- expected: all `inr_formatter_test.dart`, `category_repository_test.dart`, and `category_manager_widget_test.dart` tests pass offline with 0 failures.
