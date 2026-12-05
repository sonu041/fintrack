import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_utils.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/valuation_repository.dart';
import '../../domain/portfolio/portfolio_aggregator.dart';

/// Injectable local calendar date (`YYYY-MM-DD`) used as the live evaluation
/// anchor (`today`) for the Home Dashboard.
final todayDateProvider = Provider<String>((ref) => todayLocalDate());

/// Stateless domain aggregator computing carry-forward portfolio snapshots.
final portfolioAggregatorProvider = Provider<PortfolioAggregator>((ref) {
  return const PortfolioAggregator();
});

/// Selected timeframe pill for the Home Dashboard Total Worth trend chart.
class DashboardTrendRangeNotifier extends Notifier<TrendRange> {
  @override
  TrendRange build() => TrendRange.threeMonths;

  void setRange(TrendRange range) {
    state = range;
  }
}

final dashboardTrendRangeProvider =
    NotifierProvider<DashboardTrendRangeNotifier, TrendRange>(
  DashboardTrendRangeNotifier.new,
);

/// Selected timeframe pill per category for Category Detail trend charts.
class CategoryDetailTrendRangeNotifier extends Notifier<TrendRange> {
  CategoryDetailTrendRangeNotifier(this.categoryId);

  final int categoryId;

  @override
  TrendRange build() => TrendRange.threeMonths;

  void setRange(TrendRange range) {
    state = range;
  }
}

final categoryDetailTrendRangeProvider = NotifierProvider.family<
    CategoryDetailTrendRangeNotifier, TrendRange, int>(
  CategoryDetailTrendRangeNotifier.new,
);

/// Reactive reverse-chronological valuation entries for a single category.
final categoryEntriesProvider =
    StreamProvider.family<List<ValuationEntry>, int>((ref, categoryId) {
  return ref
      .watch(valuationRepositoryProvider)
      .watchEntriesForCategory(categoryId);
});

/// Reactive Home Dashboard snapshot derived from Drift category and valuation
/// streams via [PortfolioAggregator] (`AD-3`).
final dashboardSnapshotProvider = Provider<AsyncValue<DashboardSnapshot>>((ref) {
  final categoriesAsync = ref.watch(allCategoriesProvider);
  final entriesAsync = ref.watch(allValuationEntriesProvider);
  final today = ref.watch(todayDateProvider);
  final aggregator = ref.watch(portfolioAggregatorProvider);

  return categoriesAsync.when(
    loading: () => const AsyncValue.loading(),
    error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
    data: (categories) => entriesAsync.when(
      loading: () => const AsyncValue.loading(),
      error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
      data: (entries) => AsyncValue.data(
        aggregator.evaluateOnDate(
          categories: categories,
          entries: entries,
          asOfDate: today,
        ),
      ),
    ),
  );
});

/// Reactive portfolio actual-only trend series derived from Drift category and
/// valuation streams (`FR-10`, `AD-3`, `AD-4`).
final portfolioTrendSeriesProvider = Provider<AsyncValue<TrendSeries>>((ref) {
  final categoriesAsync = ref.watch(allCategoriesProvider);
  final entriesAsync = ref.watch(allValuationEntriesProvider);
  final range = ref.watch(dashboardTrendRangeProvider);
  final today = ref.watch(todayDateProvider);
  final aggregator = ref.watch(portfolioAggregatorProvider);

  return categoriesAsync.when(
    loading: () => const AsyncValue.loading(),
    error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
    data: (categories) => entriesAsync.when(
      loading: () => const AsyncValue.loading(),
      error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
      data: (entries) => AsyncValue.data(
        aggregator.computePortfolioSeries(
          categories: categories,
          entries: entries,
          range: range,
          today: today,
        ),
      ),
    ),
  );
});

/// Reactive per-category actual-only trend series for Category Detail (`FR-10`, `AD-3`).
final categoryTrendSeriesProvider =
    Provider.family<AsyncValue<TrendSeries>, int>((ref, categoryId) {
  final categoriesAsync = ref.watch(allCategoriesProvider);
  final entriesAsync = ref.watch(categoryEntriesProvider(categoryId));
  final range = ref.watch(categoryDetailTrendRangeProvider(categoryId));
  final today = ref.watch(todayDateProvider);
  final aggregator = ref.watch(portfolioAggregatorProvider);

  return categoriesAsync.when(
    loading: () => const AsyncValue.loading(),
    error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
    data: (categories) {
      Category? target;
      for (final category in categories) {
        if (category.id == categoryId) {
          target = category;
          break;
        }
      }
      if (target == null) {
        return AsyncValue.data(
          TrendSeries(
            range: range,
            windowStart: today,
            windowEnd: today,
            points: const [],
            distinctEntryDateCount: 0,
          ),
        );
      }
      final resolvedCategory = target;
      return entriesAsync.when(
        loading: () => const AsyncValue.loading(),
        error: (error, stackTrace) => AsyncValue.error(error, stackTrace),
        data: (entries) => AsyncValue.data(
          aggregator.computeCategorySeries(
            category: resolvedCategory,
            entries: entries,
            range: range,
            today: today,
          ),
        ),
      );
    },
  );
});
