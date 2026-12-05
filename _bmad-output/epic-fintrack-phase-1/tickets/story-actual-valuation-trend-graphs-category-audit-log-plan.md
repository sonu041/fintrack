---
title: 'Actual Valuation Trend Graphs & Category Audit Log'
type: feature
ticket: '4'
created: '2026-12-04'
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

**Problem:** Users cannot visualize actual portfolio or per-category valuation trajectories over time (`1M`–`All`), open Category Detail from Dashboard cards, or edit/delete erroneous historical valuation entries.

**Approach:** Extend `PortfolioAggregator` with window-anchored trend series sampling, add `ValuationRepository` update/delete mutations and edit-mode reuse of `InlineCheckInSheet`, build the shared `fl_chart` `ValuationTrendChart` (`1M`, `3M`, `6M`, `1Y`, `All` + scrub tooltips) and `CategoryDetailScreen` audit log, and verify via full offline regression and Web + Android compilation.

## Boundaries & Constraints

**Always:**
- Sample actual-only trend series across `1M`, `3M`, `6M`, `1Y`, and `All` anchored at `windowStart` (using carry-forward value), distinct `entry_date` and `archived_date` cutoffs within `(windowStart, today]`, and `today`, collapsing multiple same-day check-ins to the latest `createdAt` (then `id`) (`INV-3`, `AD-4`).
- Render `"Log 2+ dates to plot your trend"` calmly without axis distortion whenever fewer than two distinct entry dates exist in the selected window (`FR-10`).
- Support interactive touch/scrub tooltips displaying exact calendar date (`d MMM y`) and formatted `INR (₹)` value (`AD-5`), reusing one shared `ValuationTrendChart` across Home Dashboard and Category Detail (`>= 48dp` range pills).
- Support reverse-chronological per-category audit log showing local creation time (`HH:mm`) when entries share a date, entry edit (`amount >= 0`, `entry_date <= today`) and two-step delete confirmation (`accentDanger`) with immediate recalculation across curves and Dashboard totals (`FR-9`, `DESIGN.md`).
- Scope Phase 1 builds & smoke verification strictly to **Web** and **Android** (no iOS/other runtimes needed; zero network/telemetry calls per `INV-1`).

**Never:**
- Add Expected/Ideal projections, Goal-vs-Actual overlays, Financial Goals screens, or Export/Import flows (Phase 2+).
- Duplicate math keypad / date picker / validation logic when editing audit log entries — reuse `InlineCheckInSheet` with edit mode + `excludeEntryId`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
| :--- | :--- | :--- | :--- |
| Multi-date trend sampling | Portfolio/category entries across `2026-03`–`2026-12` + `archived_date` | `1M`/`3M`/`6M`/`1Y`/`All` anchor at bounded start date with carry-forward value, include archive cutoff drops, and end at `today` | Empty DB yields empty series |
| `< 2` distinct dates | 0 entries, or 2 entries on same single date in window | Shows calm dot + `"Log 2+ dates to plot your trend"` (range pills stay interactive) | Zero-span & empty axes avoided |
| Flat non-zero curve | Two dates both at `₹4,20,000` | Renders flat horizontal curve cleanly with padded `[minY, maxY]` bounds and tooltip readout | No NaN/zero-division axis crash |
| Scrub / hover tooltip | Touch/drag along `ValuationTrendChart` | Updates scrub readout and `fl_chart` tooltip with exact date + `InrFormatter.format` amount | Clears cleanly back to latest point |
| Audit log edit & delete | Same-date sibling entries; edit `amount`/`date`; delete entry | Same-day rows display `HH:mm`; edit validates `>= 0` & non-future; delete requires Confirm (`Cancel` vs `Delete`); Dashboard/graphs recalculate immediately | Removing last entry restores `₹0` + `"No entries yet"` |
| Offline Web + Android | `flutter analyze`, `flutter test`, `flutter build web` (Android optional release check) | `0` analyzer issues, full regression suite passes (`+75+`), Web bundle compiles cleanly with `sqlite3.wasm` + `drift_worker.js` | Missing entry id throws `ValuationNotFoundException` |

</frozen-after-approval>

## Code Map

- Existing Story 1–3 code to reuse/extend:
  - `lib/core/utils/date_utils.dart` -- add month-subtraction helper `subtractCalendarMonths(YYYY-MM-DD, int months)` and `HH:mm` local time formatter `formatTimeOfDayFromEpoch(int epochMs)`
  - `lib/domain/portfolio/portfolio_aggregator.dart` -- add `TrendRange`, `TrendPoint`, `TrendSeries`, `computePortfolioSeries`, `computeCategorySeries`, and optional `excludeEntryId` on `computeDeltaPreview`
  - `lib/data/repositories/valuation_repository.dart` -- add `ValuationNotFoundException`, `updateEntry`, and `deleteEntry`
  - `lib/features/check_in/inline_check_in_sheet.dart` -- support optional `ValuationEntry? editingEntry` (`"Update Valuation"` CTA, prefill entry `amount` + `entryDate`, `excludeEntryId` delta preview)
  - `lib/features/dashboard/dashboard_providers.dart`, `dashboard_screen.dart`, `widgets/hero_worth_card.dart` -- add `dashboardTrendRangeProvider`, `portfolioTrendSeriesProvider`, `categoryDetailTrendRangeProvider`, `categoryEntriesProvider`, wire live `ValuationTrendChart` into `HeroWorthCard` and `CategoryDetailScreen` onto `CategoryCard.onTap`
- Toolchain rule: import `package:material_ui/material_ui.dart` (`Flutter 3.50.1`), `package:fl_chart/fl_chart.dart` (`^1.3.2`, using `LineTouchTooltipData(getTooltipColor: ..., getTooltipItems: ...)`), and run `flutter` CLI commands with `BypassSandbox: true`.
- New modules & tests to create:
  - `lib/features/charts/valuation_trend_chart.dart` -- shared `fl_chart` `LineChart` wrapper (`ValuationTrendChart`) with `1M`–`All` `>= 48dp` pills, scrub readout bar, tooltip, and `< 2` date empty state
  - `lib/features/categories/category_detail_screen.dart` -- Category Detail (`+` quick check-in, actual trend chart, reverse-chronological audit log rows with same-day timestamps, Edit, two-step Delete)
  - `test/features/charts/valuation_trend_chart_test.dart`, `test/features/categories/category_detail_screen_test.dart` (plus extended tests in `portfolio_aggregator_test.dart` and `valuation_repository_test.dart`)

## Tasks & Acceptance

**Execution:**
- [x] `lib/core/utils/date_utils.dart`, `lib/domain/portfolio/portfolio_aggregator.dart`, & `test/domain/portfolio_aggregator_test.dart` -- add `subtractCalendarMonths` (clamped month-end), `formatTimeOfDayFromEpoch`, `TrendRange` (`1M`–`All`), `TrendPoint`, `TrendSeries`, `computePortfolioSeries`, `computeCategorySeries`, and `excludeEntryId` support in `computeDeltaPreview`; add unit tests for window anchoring, multi-year `All`, archive cutoffs, `< 2` distinct dates, same-day collapse, and excluded edit preview -- satisfies `INV-3`, `AD-4`, `FR-10`.
- [x] `lib/data/repositories/valuation_repository.dart` & `test/data/valuation_repository_test.dart` -- add `ValuationNotFoundException`, `updateEntry(id, amount, entryDate, {todayDate})` (same `roundToPaise`, non-negative, non-future validation), and `deleteEntry(id)` plus Drift integration tests verifying reactive recalculation and last-entry removal returning `₹0` -- fulfills `FR-9`, `AD-1`, `AD-2`.
- [x] `lib/features/charts/valuation_trend_chart.dart` & `test/features/charts/valuation_trend_chart_test.dart` -- implement shared `ValuationTrendChart` wrapping `fl_chart` `LineChart` with `1M`–`All` `>= 48dp` pills, date/INR readout + interactive touch/scrub tooltip, flat-line axis padding, and `"Log 2+ dates to plot your trend"` state across light/dark themes -- satisfies `FR-10`, `AD-5`, `DESIGN.md`.
- [x] `lib/features/check_in/inline_check_in_sheet.dart` & `lib/features/categories/category_detail_screen.dart` -- extend `InlineCheckInSheet` cleanly for `editingEntry`, and build `CategoryDetailScreen` (summary card + `+` check-in + `ValuationTrendChart` + reverse-chronological audit log with same-day `HH:mm` timestamps, Edit, and two-step inline Delete confirmation) -- fulfills `FR-9`, `FR-10`, `EXPERIENCE.md`.
- [x] `lib/features/dashboard/dashboard_providers.dart`, `widgets/hero_worth_card.dart`, `dashboard_screen.dart`, & `test/features/categories/category_detail_screen_test.dart` + `dashboard_screen_test.dart` -- wire live `ValuationTrendChart` into `HeroWorthCard` (retaining `Key('hero-trend-chart-slot')`), navigate to `CategoryDetailScreen` on card tap, add full audit log edit/delete + end-to-end recalculation widget tests, and verify Web/Android build readiness (`flutter analyze`, `flutter test`, `flutter build web`) -- closes automated `INST-3` suite cleanly before user's HITL smoke & dogfooding sign-off.

**Acceptance Criteria:**
- Given entries across 2+ dates, when viewing Home Dashboard or Category Detail and switching `1M`, `3M`, `6M`, `1Y`, `All`, then window-anchored actual-only curves render with touch/scrub tooltips displaying exact date and `INR (₹)` value, while `< 2` distinct dates render `"Log 2+ dates to plot your trend"` cleanly.
- Given Category Detail audit log, when editing an entry (`amount >= 0`, `entry_date <= today`) or confirming two-step deletion, then Drift updates immediately, same-day sibling timestamps display cleanly, and both category chart and Dashboard Total Worth recalculate without reload.
- Given the full automated Phase 1 regression suite (`flutter analyze`, `flutter test`) and offline Web bundle (`flutter build web`), when executed locally, then all tests and Web build pass with zero issues (with user HITL Web/Android release smoke checks and 4-week dogfooding tracked cleanly for final epic acceptance).

## Implementation Notes

- Implemented Story 4 across `lib/core/utils/date_utils.dart`, `lib/domain/portfolio/portfolio_aggregator.dart`, `lib/data/repositories/valuation_repository.dart`, `lib/features/charts/valuation_trend_chart.dart`, `lib/features/check_in/inline_check_in_sheet.dart`, `lib/features/categories/category_detail_screen.dart`, `lib/features/dashboard/` (`dashboard_providers.dart`, `dashboard_screen.dart`, `widgets/hero_worth_card.dart`), and tests (`test/core/date_utils_test.dart`, `test/domain/portfolio_aggregator_test.dart`, `test/data/valuation_repository_test.dart`, `test/features/charts/valuation_trend_chart_test.dart`, `test/features/categories/category_detail_screen_test.dart`, `test/features/dashboard/dashboard_screen_test.dart`, `test/features/check_in/inline_check_in_sheet_test.dart`).
- Re-engaged implementer for all 5 `quick` review patches (`computeDeltaPreview` `id` tie-breaking, `CategoryDetailScreen` loading/error gating, responsive `Wrap` confirmation buttons at `2.0x` scale, unclipped boundary chart dots with `FlClipData.none()`, and clearing `_confirmDeleteEntryId` before Edit/`+`); post-patch `flutter analyze` (`No issues found!`), `flutter test -r expanded` (`+79: All tests passed!`), and `flutter build web --no-wasm-dry-run` (`Built build\web`) exited `0`.
- HITL user verification remaining per ticket `hitl: true`: offline Web + Android release smoke checks (`INST-3`) and personal 4-week dogfooding check-in log (`INST-2`) prior to closing Epic `epic-fintrack-phase-1`.

## Plan Change Log

## Review Triage Log

- **Pass 1 (`quick`):** `0` high / `2` medium / `3` low / `0` false / `0` maybe-false — **All 5 patched & verified:**
  - `lib/features/categories/category_detail_screen.dart:119-131` — **medium / patch -> fixed**: Gated `CategoryDetailScreen` body on `entriesAsync.when(...)` and disabled `+` until data loads (`+` widget test).
  - `lib/features/categories/category_detail_screen.dart:498-516` — **medium / patch -> fixed**: Replaced fixed `Row` with `Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end)` (`+` `2.0x` text scale confirmation test).
  - `lib/domain/portfolio/portfolio_aggregator.dart:290` & `inline_check_in_sheet.dart:345-355` — **low / patch -> fixed**: Added `referenceId` tie-breaker matching `_compareEntryPriority` (`+` unit test).
  - `lib/features/charts/valuation_trend_chart.dart:162-174` — **low / patch -> fixed**: Wrapped `LineChart` in `6dp` horizontal padding with `FlClipData.none()` so boundary dots paint unclipped.
  - `lib/features/categories/category_detail_screen.dart:147,337` — **low / patch -> fixed**: Added `_openCheckIn` clearing `_confirmDeleteEntryId` & `_deleteError` before opening the sheet (`+` widget test).

## Design Notes

- **End-of-Month Range Anchoring (`date_utils.dart`):** Subtracting `1M` from `2026-03-31` clamps day to `28` (`2026-02-28`) rather than Dart's `DateTime` rollover into March (`2026-03-03`), keeping window cutoffs intuitive and monotonic.
- **Edit-Mode Reuse (`inline_check_in_sheet.dart`):** Passing `ValuationEntry? editingEntry` sets initial `_expr` and `_selectedDate` from `editingEntry`, skips itself via `excludeEntryId` when computing live `DeltaPreview`, swaps CTA text to `'Update Valuation'`, and calls `updateEntry` instead of duplicating keypad UI.
- **HITL Note (`INST-2` / `INST-3`):** Automated unit, repository, and widget regressions close in code; the 4-week personal dogfooding audit and offline Web/Android release smoke verification stay with the user per ticket `hitl: true`.

## Verification

**Commands:**
- `C:\Software\flutter\bin\flutter.bat analyze` (with `BypassSandbox: true`) -- expected: `No issues found!`, exit `0`.
- `C:\Software\flutter\bin\flutter.bat test -r expanded` (with `BypassSandbox: true`) -- expected: all Phase 1 unit, Drift repository, chart, check-in, category, and dashboard widget tests pass with 0 failures.
- `C:\Software\flutter\bin\flutter.bat build web --no-wasm-dry-run` (with `BypassSandbox: true`) -- expected: Web bundle compiles cleanly with `sqlite3.wasm` and `drift_worker.js`.

**Manual checks (HITL `INST-2` / `INST-3`):**
- User verifies offline Web + Android release builds across all 4 surfaces and completes personal 4-week dogfooding check-in log before epic closure.
