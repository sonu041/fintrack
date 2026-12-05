# Walkthrough: Story 4 — Actual Valuation Trend Graphs & Category Audit Log

Target: [Story 4 Spec](../tickets/story-actual-valuation-trend-graphs-category-audit-log.md) · [Story 4 Plan](../tickets/story-actual-valuation-trend-graphs-category-audit-log-plan.md)
Current block: **Block 1 — Intent**

## Blocks

- [ ] **Block 1 — Intent** _(in-progress)_
  - Source: [story-actual-valuation-trend-graphs-category-audit-log.md](../tickets/story-actual-valuation-trend-graphs-category-audit-log.md#L15-L17) (scoped to Web & Android per 2026-12-04 decision in [epic-fintrack-phase-1.md](../epic-fintrack-phase-1.md#L85))
  - Completes Phase 1 by embedding interactive actual-only valuation trend graphs (`1M`, `3M`, `6M`, `1Y`, `All`) with touch/scrub tooltips onto Story 2's Home Dashboard and Category Detail surfaces, and adding a reverse-chronological per-category audit log to edit or delete Story 3's entries. Closes Epic verification with an automated regression suite plus the user's 4-week personal dogfooding audit and offline Web/Android release smoke checks.

- [ ] **Block 2 — Broad strokes** _(unvisited)_
  - [PortfolioAggregator.computePortfolioSeries / computeCategorySeries](../../../lib/domain/portfolio/portfolio_aggregator.dart#L420-L488) — Pure-Dart window-anchored carry-forward trend generator across `1M`–`All`.
  - [ValuationTrendChart](../../../lib/features/charts/valuation_trend_chart.dart#L13-L101) — Shared `fl_chart` `LineChart` widget with `>= 48dp` range pills, scrub readout/tooltip, and `< 2` date empty state.
  - [portfolioTrendSeriesProvider / categoryTrendSeriesProvider](../../../lib/features/dashboard/dashboard_providers.dart#L87-L158) — Reactive Riverpod wiring combining Drift streams with selected timeframes.
  - [CategoryDetailScreen](../../../lib/features/categories/category_detail_screen.dart#L20-L166) — Category Detail screen pairing `ValuationTrendChart`, `+` check-in, and the reverse-chronological edit/delete audit log.
  - [ValuationRepository.updateEntry / deleteEntry](../../../lib/data/repositories/valuation_repository.dart#L148-L194) — Validated Drift mutations driving immediate Dashboard and curve recalculation.

- [ ] **Block 3 — Slice: Trend series & interactive `fl_chart` graphing** _(unvisited)_
  - Window-anchored sampling avoids daily-point bloat by sampling only at `windowStart` (using carry-forward valuation), distinct `entry_date` and `archived_date` cutoffs inside the window, and `today`, while requiring at least 2 distinct entry dates inside the window before plotting. `ValuationTrendChart` renders that series via `fl_chart` with `6dp` unclipped dot padding, touch-scrub readout updates, and `>= 48dp` `1M`–`All` pills.
  - [subtractCalendarMonths](../../../lib/core/utils/date_utils.dart#L97-L113) — Clamps month-end dates when computing `1M`–`1Y` window start dates.
  - [_buildSeries](../../../lib/domain/portfolio/portfolio_aggregator.dart#L490-L558) — Event-sampled trajectory builder, distinct window date counter, and archive-cutoff inclusion.
  - [ValuationTrendChart._buildChartBody & _EmptyTrendState](../../../lib/features/charts/valuation_trend_chart.dart#L103-L496) — Y-axis padding (safe for flat lines), `FlClipData.none()`, touch scrubbing, tooltips, and `"Log 2+ dates to plot your trend"` state.
  - [HeroWorthCard](../../../lib/features/dashboard/widgets/hero_worth_card.dart#L110-L116) & [DashboardScreen](../../../lib/features/dashboard/dashboard_screen.dart#L77-L101) — Replaces the Hero placeholder slot with live `ValuationTrendChart` (`dashboardTrendRangeProvider`).

- [ ] **Block 4 — Slice: Category Detail, edit-mode reuse & audit log** _(unvisited)_
  - Tapping any Dashboard category card pushes `CategoryDetailScreen`, which gates its summary and list on `categoryEntriesProvider` so loading/error states never flash `₹0`. Rows with multiple same-day check-ins reveal local `HH:mm` times, editing reuses `InlineCheckInSheet` with `editingEntry` and `(createdAt, id)` tie-broken `computeDeltaPreview`, and deleting uses a wrapping two-step inline confirmation before deleting from Drift.
  - [CategoryDetailScreen](../../../lib/features/categories/category_detail_screen.dart#L69-L560) — `_openCheckIn`, `entriesAsync.when(...)` gating, `_AuditLogRowCard`, and `Wrap` confirmation buttons.
  - [InlineCheckInSheet](../../../lib/features/check_in/inline_check_in_sheet.dart#L83-L372) — Edit-mode initialization (`Update Valuation`), `referenceId` / `excludeEntryId` delta preview, and `updateEntry` save path.
  - [PortfolioAggregator.computeDeltaPreview](../../../lib/domain/portfolio/portfolio_aggregator.dart#L271-L317) — Deterministic `(entryDate, createdAt, id)` prior resolution during edits.
  - [ValuationRepository](../../../lib/data/repositories/valuation_repository.dart#L36-L194) — Shared `_validateAndNormalize`, `updateEntry`, `deleteEntry`, and `ValuationNotFoundException`.
  - [formatTimeOfDayFromEpoch](../../../lib/core/utils/date_utils.dart#L117-L123) — Formats UTC epoch ms into local `HH:mm` labels for same-day siblings.

- [ ] **Block 5 — Periphery: Providers & test suite** _(unvisited)_
  - [dashboard_providers.dart](../../../lib/features/dashboard/dashboard_providers.dart#L19-L158) — Range notifiers and family providers for portfolio and category trend series.
  - [date_utils_test.dart](../../../test/core/date_utils_test.dart) & [portfolio_aggregator_test.dart](../../../test/domain/portfolio_aggregator_test.dart) — Unit tests for month clamping, `HH:mm`, trend series sampling, and `referenceId` tie-breaking.
  - [valuation_repository_test.dart](../../../test/data/valuation_repository_test.dart) — Drift integration tests for `updateEntry`, `deleteEntry`, and `ValuationNotFoundException`.
  - [valuation_trend_chart_test.dart](../../../test/features/charts/valuation_trend_chart_test.dart), [category_detail_screen_test.dart](../../../test/features/categories/category_detail_screen_test.dart), [dashboard_screen_test.dart](../../../test/features/dashboard/dashboard_screen_test.dart), [inline_check_in_sheet_test.dart](../../../test/features/check_in/inline_check_in_sheet_test.dart) — Widget, scrubbing, `2.0x` confirmation wrap, and end-to-end recalculation tests (`+79` passing).
