---
title: 'Home Dashboard & Carry-Forward Net Worth'
type: feature
ticket: '2'
created: '2026-12-03'
status: built
baseline_revision: NO_VCS
route: full
route_source: auto
risk: medium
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

**Problem:** Story 1's `DashboardScreen` currently renders static `₹0` balances and does not compute carry-forward net worth, `Liquid` vs. `Locked` splits, category staleness badges, or quick `+` entry affordances from `valuation_entries`.

**Approach:** Add `PortfolioAggregator`, read-side `ValuationRepository` streams, Riverpod dashboard state, and the complete single-hub `HeroWorthCard` + `CategoryCard` Home Dashboard displaying Indian `INR (₹)` totals, `Liquid`/`Locked` allocation, staleness badges, and empty/all-archived states.

## Boundaries & Constraints

**Always:**
- Compute valuation on any local calendar date $t$ (`YYYY-MM-DD`) by carrying forward each category's latest `valuation_entries` row where `entry_date <= t`, tie-broken by latest `created_at` (then `id`), and contributing `0.0` whenever `archived_date != null && archived_date <= t` (`INV-3`, `AD-4`).
- Normalize all summed totals with `roundToPaise` (`AD-2`), format via `InrFormatter` (`en_IN` up to 2 decimals), and apply `AppTheme.tabularFigures` across totals, splits, and staleness text.
- Render directly to the single-hub Home Dashboard with zero bottom navigation bar, minimum `48x48dp` interactive targets on `+` and `Manage`, `DESIGN.md` light/dark tokens, and graceful wrapping under large OS font scaling (`C6`).

**Never:**
- Implement Story 3 (`3`: inline `+` math check-in bottom sheet, `ExpressionEvaluator`, valuation writes) or Story 4 (`4`: interactive `fl_chart` trend curves, scrub tooltips, or Category Detail audit log); keep Hero trend chart slot and `+`/card taps as non-intrusive seams only.
- Display or calculate daily expense/budget tracking, Financial Goals, Expected/Ideal overlays, or make any network call (`INV-1`).
- Alter Story 1's category seeding, CI duplicate guard, or non-destructive archival rules (`INV-4`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
| :--- | :--- | :--- | :--- |
| Fresh seeded launch | 4 starter categories, 0 entries | Total `₹0`, `Liquid ₹0` / `Locked ₹0`, empty split bar, `"No entries yet"` pills, `"Tap + on any category to record your first check-in"` | Zero division guarded |
| Staggered carry-forward | `Stock` `2026-11-28` `₹5,00,000`; `PPF` `2026-11-10` `₹2,00,000`; eval `2026-12-02` & `2026-11-20` | On `2026-12-02`: Total `₹7,00,000` (`Liquid ₹5,00,000`, `Locked ₹2,00,000`), `"Updated 4d ago"` & `"Updated 22d ago"`; on `2026-11-20`: Total `₹2,00,000` (`Locked` only) | Missing prior entries contribute `0.0` |
| Same-day multiple entries | Two entries on `2026-12-02` with different `created_at` | Latest `created_at` wins for `2026-12-02`; `Updated today` badge shown | Deterministic tie-break via `id` |
| Archive cutoff boundary | `Fixed Deposit` `₹3,00,000` on `2026-10-01`, `archived_date = '2026-11-15'` | Excluded on `2026-12-02` and `2026-11-15` (`₹0`); included on `2026-11-01` (`₹3,00,000`) | Preserves archived history cleanly |
| All categories archived | All categories have `archived_date <= today` | Hero shows `₹0`; body renders `"All categories archived"` card linking to Category Manager | Safe empty layout |
| Large scale & dark mode | `themeMode: dark`, `textScaler: 1.6`, multi-crore `₹1,25,40,000.50` | Light/dark tokens applied; multi-crore INR text & cards wrap with 0 `RenderFlex` overflow | `tabularFigures` preserved |

</frozen-after-approval>

## Code Map

- Existing Story 1 foundation to reuse (do not break):
  - `pubspec.yaml` -- `material_ui: ^1.1.0`, `drift: ^2.35.4`, `drift_flutter: ^0.3.1`, `flutter_riverpod: ^3.5.0`, `intl: ^0.20.3`
  - `lib/core/theme/app_theme.dart` -- `FinTrackColors` light/dark tokens, `AppTheme.tabularFigures`, `AppTheme.minTapTarget` (`48`)
  - `lib/core/utils/currency_utils.dart` -- `roundToPaise`, `InrFormatter.format`
  - `lib/core/utils/date_utils.dart` -- extend `formatLocalDate`/`todayLocalDate` with calendar parsing, day-delta, and staleness label helpers
  - `lib/data/db/tables.dart` & `lib/data/db/app_database.dart` -- `LiquidityType`, `Categories`, `ValuationEntries`, `AppDatabase`, `Category`, `ValuationEntry`
  - `lib/data/repositories/category_repository.dart` -- `appDatabaseProvider`, `activeCategoriesProvider`, `CategoryRepository`
  - `lib/features/categories/category_visuals.dart` -- `CategoryBadge`, `LiquidityPill`
  - `lib/features/dashboard/dashboard_screen.dart` -- replace Story 1 placeholder body while preserving `Manage` route to `CategoryManagerScreen`
- Note on toolchain execution: UI/theme/widget-test files must import `package:material_ui/material_ui.dart` for clean `flutter analyze` on Flutter 3.50.1; run `C:\Software\flutter\bin\flutter.bat analyze` and `C:\Software\flutter\bin\flutter.bat test` with `BypassSandbox: true` (`shared.bat` lockfile & `Pub\Cache` are outside sandbox).
- New Story 2 modules & tests to create:
  - `lib/data/repositories/valuation_repository.dart` -- read-side `ValuationRepository` streams (`watchAllEntries`, `watchEntriesForCategory`) & Riverpod providers
  - `lib/domain/portfolio/portfolio_aggregator.dart` -- stateless carry-forward & archive-cutoff engine (`DashboardSnapshot`, `CategoryDashboardItem`, `PortfolioAggregator`)
  - `lib/features/dashboard/dashboard_providers.dart` -- injectable `todayDateProvider` and reactive `dashboardSnapshotProvider`
  - `lib/features/dashboard/widgets/hero_worth_card.dart` & `lib/features/dashboard/widgets/category_card.dart` -- `HeroWorthCard` (Net Worth + `Liquid`/`Locked` split bar + reserved Story 4 chart slot) & interactive `CategoryCard` (`>= 48x48` `+` hit target)
  - `test/core/date_utils_test.dart`, `test/domain/portfolio_aggregator_test.dart`, `test/features/dashboard/dashboard_screen_test.dart` (plus update `test/features/categories/category_manager_widget_test.dart` if Story 1 assertions on Home placeholder copy change)

## Tasks & Acceptance

**Execution:**
- [x] `lib/core/utils/date_utils.dart` & `test/core/date_utils_test.dart` -- add `parseLocalDate`, `daysBetweenCalendarDates` (UTC-midnight safe), `formatDisplayDate` (`2 Dec 2026`), and `formatStalenessBadge(entryDate, asOfDate)` (`"No entries yet"`, `"Updated today"`, `"Updated Xd ago"`) with unit tests -- isolates calendar-date math (`AD-4`) from DST skew.
- [x] `lib/data/repositories/valuation_repository.dart` -- implement `ValuationRepository` (`watchAllEntries()`, `watchEntriesForCategory(int categoryId)`) and Riverpod providers (`valuationRepositoryProvider`, `allValuationEntriesProvider`), plus `allCategoriesProvider` (`watchAllCategories`) or combined stream in `CategoryRepository`/`dashboard_providers.dart` -- exposes reactive Drift `valuation_entries` streams (`AD-1`, `AD-3`) ready for Stories 2–4.
- [x] `lib/domain/portfolio/portfolio_aggregator.dart` & `test/domain/portfolio_aggregator_test.dart` -- implement pure Dart `PortfolioAggregator.evaluateOnDate` (`resolveEffectiveEntry`, carry-forward `entry_date <= t` ordered by `(entryDate, createdAt, id)`, `archived_date <= t` exclusion, `roundToPaise` totals & Liquid/Locked splits) and unit tests covering every Matrix row + Drift stream integration -- verifies `INV-3`, `AD-2`, `AD-4`.
- [x] `lib/features/dashboard/dashboard_providers.dart`, `lib/features/dashboard/widgets/hero_worth_card.dart`, `lib/features/dashboard/widgets/category_card.dart`, `lib/features/dashboard/dashboard_screen.dart` -- wire `todayDateProvider` + `dashboardSnapshotProvider` and build the complete single-hub Dashboard (`HeroWorthCard` with `Total Net Worth`, `As of ...`, proportional `Liquid`/`Locked` bar + legend, Story 4 trend-graph slot placeholder; `Asset Categories` header with `N active`; seeded check-in hint; `All categories archived` card; `CategoryCard` with `CategoryBadge`, `LiquidityPill`, staleness pill, tabular `₹` amount, and isolated `>= 48x48dp` `+` button + card-tap hooks) -- satisfies `R3`, `R4`, `DESIGN.md`, `EXPERIENCE.md`.
- [x] `test/features/dashboard/dashboard_screen_test.dart` & Story 1 widget test alignment -- test fresh seeded empty launch, populated staggered carry-forward Dashboard, all-archived card, dark mode, large `1.6x` text scaling without overflow, `>= 48x48dp` `+` tap target, and tabular figures, and verify zero regressions in existing tests -- proves all Story 2 ACs and Matrix scenarios pass.

**Acceptance Criteria:**
- Given active categories and local `valuation_entries` across staggered dates and archived cutoffs, when FinTrack launches offline, then Home Dashboard opens directly (with zero bottom tab bar) displaying carry-forward Total Net Worth in Indian `INR (₹)`, `Liquid` vs. `Locked` proportional split, and active category cards with accurate staleness badges.
- Given empty entries or all-archived categories, when Home Dashboard renders, then empty categories show `₹0` with `"No entries yet"` and the first check-in hint, while all-archived shows `₹0` and `"All categories archived"` linking to Category Manager.
- Given Light mode, Dark mode, and large OS font scaling (`1.6x`), when viewing multi-crore `INR (₹)` values, then `DESIGN.md` tokens, tabular figures, and `>= 48dp` `+` touch targets hold without overflow or clipping.

## Implementation Notes

- Implemented Story 2 across `lib/core/utils/date_utils.dart`, `lib/data/repositories/category_repository.dart`, `lib/data/repositories/valuation_repository.dart`, `lib/domain/portfolio/portfolio_aggregator.dart`, `lib/features/dashboard/` (`dashboard_providers.dart`, `dashboard_screen.dart`, `widgets/hero_worth_card.dart`, `widgets/category_card.dart`), and tests (`test/core/date_utils_test.dart`, `test/domain/portfolio_aggregator_test.dart`, `test/features/dashboard/dashboard_screen_test.dart`, plus Story 1 widget test alignment).
- Re-engaged implementer for 2 `quick` review patches (`CategoryCard` header `Wrap` for multi-crore wrapping at `1.0x–1.2x` scale and `DashboardScreen` gating `_EmptyCategoriesCard` on `snapshot.allCategoriesArchived`); post-patch `flutter analyze` (`No issues found!`) and `flutter test -r expanded` (`+38: All tests passed!`) exited `0`. Interactive `+` check-in sheet (Story 3) and `fl_chart` trend curves / audit log (Story 4) remain cleanly deferred at their UI seams.

## Plan Change Log

## Review Triage Log

- **Pass 1 (`quick`):** `0` high / `1` medium / `1` low / `0` false / `0` maybe-false — **Both patched & verified:**
  - `lib/features/dashboard/widgets/category_card.dart:77-130` — **medium / patch -> fixed**: Replaced rigid `Row(Expanded(nameWidget), amountWidget)` with `SizedBox(width: constraints.maxWidth, child: Wrap(alignment: WrapAlignment.spaceBetween, ...))` so long category names and multi-crore `INR (₹)` amounts wrap cleanly at `1.0x–1.2x` scale (`+` widget test at `390dp`).
  - `lib/features/dashboard/dashboard_screen.dart:96-97` — **low / patch -> fixed**: Gated `"All categories archived"` on `snapshot.allCategoriesArchived` and added `"No categories yet"` fallback via shared `_EmptyCategoriesCard` (`+` zero-category widget test).

## Design Notes

- **Archive Cutoff in Live Dashboard (`dashboard_providers.dart`):** Filter active Dashboard categories as `archivedDate == null || archivedDate!.compareTo(today) > 0` inside `PortfolioAggregator.evaluateOnDate`, reading from an `allCategoriesProvider` stream (`_db.select(categories)`). Keeping all categories in `PortfolioAggregator` lets the exact same method answer both live `today` snapshots and historical `targetDate` queries cleanly for Story 4's trend graphs.
- **Liquid vs. Locked Bar Proportions (`hero_worth_card.dart`):** Display single-decimal percentages (`45.2%` / `54.8%`) computed only when `totalWorth > 0`, clamping visual flex weights safely so tiny fractions never cause zero-width division or bar overflow; when `totalWorth == 0`, draw a neutral `surfaceSubtle` track without misleading colored segments.
- **Interactive Seams for Stories 3 & 4:** Accept optional `VoidCallback? onTap` and `VoidCallback? onQuickCheckIn` on `CategoryCard` so Story 2 provides isolated `>= 48x48dp` Material hit boxes (with friendly placeholder feedback when unset) that Stories 3 & 4 replace directly without reworking layout.

## Verification

**Commands:**
- `C:\Software\flutter\bin\flutter.bat analyze` (with `BypassSandbox: true`) -- expected: `No issues found!`, exit `0`.
- `C:\Software\flutter\bin\flutter.bat test -r expanded` (with `BypassSandbox: true`) -- expected: all unit and widget tests across `test/` pass with 0 failures.
