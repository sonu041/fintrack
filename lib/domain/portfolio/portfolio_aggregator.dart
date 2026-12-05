import 'dart:collection' show SplayTreeSet;

import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../data/db/app_database.dart';
import '../../data/db/tables.dart';

/// Timeframe windows for actual valuation trend charts (`FR-10`, `AD-4`).
enum TrendRange {
  oneMonth('1M', 1),
  threeMonths('3M', 3),
  sixMonths('6M', 6),
  oneYear('1Y', 12),
  all('All', null);

  const TrendRange(this.label, this.months);

  final String label;
  final int? months;
}

/// Single sampled actual-valuation coordinate in a [TrendSeries].
@immutable
class TrendPoint {
  const TrendPoint({
    required this.date,
    required this.value,
    required this.dayOffset,
  });

  final String date;
  final double value;
  final double dayOffset;

  @override
  bool operator ==(Object other) {
    return other is TrendPoint &&
        other.date == date &&
        other.value == value &&
        other.dayOffset == dayOffset;
  }

  @override
  int get hashCode => Object.hash(date, value, dayOffset);
}

/// Window-anchored actual valuation trajectory over [TrendRange].
@immutable
class TrendSeries {
  TrendSeries({
    required this.range,
    required this.windowStart,
    required this.windowEnd,
    required List<TrendPoint> points,
    required this.distinctEntryDateCount,
  }) : points = List.unmodifiable(points);

  final TrendRange range;
  final String windowStart;
  final String windowEnd;
  final List<TrendPoint> points;
  final int distinctEntryDateCount;

  bool get isEmpty => points.isEmpty;

  /// True only when at least 2 distinct entry dates exist in `[windowStart, windowEnd]`.
  bool get hasPlottableTrend =>
      distinctEntryDateCount >= 2 && points.length >= 2;

  double? get latestValue => points.isEmpty ? null : points.last.value;

  String? get latestDate => points.isEmpty ? null : points.last.date;

  @override
  bool operator ==(Object other) {
    return other is TrendSeries &&
        other.range == range &&
        other.windowStart == windowStart &&
        other.windowEnd == windowEnd &&
        other.distinctEntryDateCount == distinctEntryDateCount &&
        listEquals(other.points, points);
  }

  @override
  int get hashCode => Object.hash(
        range,
        windowStart,
        windowEnd,
        distinctEntryDateCount,
        Object.hashAll(points),
      );
}

/// Carry-forward valuation summary for one active category as of a target date.
@immutable
class CategoryDashboardItem {
  const CategoryDashboardItem({
    required this.category,
    required this.effectiveAmount,
    required this.latestEntry,
    required this.stalenessLabel,
  });

  final Category category;
  final double effectiveAmount;
  final ValuationEntry? latestEntry;
  final String stalenessLabel;

  bool get hasEntry => latestEntry != null;

  @override
  bool operator ==(Object other) {
    return other is CategoryDashboardItem &&
        other.category == category &&
        other.effectiveAmount == effectiveAmount &&
        other.latestEntry == latestEntry &&
        other.stalenessLabel == stalenessLabel;
  }

  @override
  int get hashCode => Object.hash(
        category,
        effectiveAmount,
        latestEntry,
        stalenessLabel,
      );
}

/// Aggregated portfolio state evaluated on a calendar date (`YYYY-MM-DD`).
@immutable
class DashboardSnapshot {
  DashboardSnapshot({
    required this.asOfDate,
    required this.totalWorth,
    required this.liquidTotal,
    required this.lockedTotal,
    required List<CategoryDashboardItem> categories,
    required this.totalCategoryCount,
  }) : categories = List.unmodifiable(categories);

  final String asOfDate;
  final double totalWorth;
  final double liquidTotal;
  final double lockedTotal;
  final List<CategoryDashboardItem> categories;
  final int totalCategoryCount;

  /// True when at least one category exists in the ledger and all are archived
  /// as of [asOfDate].
  bool get allCategoriesArchived =>
      totalCategoryCount > 0 && categories.isEmpty;

  /// True when at least one active category has an effective valuation entry
  /// on or before [asOfDate].
  bool get hasAnyEntries => categories.any((item) => item.hasEntry);

  /// Normalized `[0.0, 1.0]` share of [totalWorth] held in Liquid categories.
  double get liquidFraction =>
      totalWorth > 0 ? (liquidTotal / totalWorth).clamp(0.0, 1.0) : 0.0;

  /// Normalized `[0.0, 1.0]` share of [totalWorth] held in Locked categories.
  double get lockedFraction =>
      totalWorth > 0 ? (lockedTotal / totalWorth).clamp(0.0, 1.0) : 0.0;

  /// Percentage `[0.0, 100.0]` of [totalWorth] held in Liquid categories.
  double get liquidPercent =>
      totalWorth > 0 ? ((liquidTotal / totalWorth) * 100.0).clamp(0.0, 100.0) : 0.0;

  /// Percentage `[0.0, 100.0]` of [totalWorth] held in Locked categories.
  double get lockedPercent =>
      totalWorth > 0 ? ((lockedTotal / totalWorth) * 100.0).clamp(0.0, 100.0) : 0.0;

  @override
  bool operator ==(Object other) {
    return other is DashboardSnapshot &&
        other.asOfDate == asOfDate &&
        other.totalWorth == totalWorth &&
        other.liquidTotal == liquidTotal &&
        other.lockedTotal == lockedTotal &&
        other.totalCategoryCount == totalCategoryCount &&
        listEquals(other.categories, categories);
  }

  @override
  int get hashCode => Object.hash(
        asOfDate,
        totalWorth,
        liquidTotal,
        lockedTotal,
        totalCategoryCount,
        Object.hashAll(categories),
      );
}

/// Live comparison of a candidate valuation against the category's
/// chronologically preceding entry (`FR-7`, `C5`).
@immutable
class DeltaPreview {
  const DeltaPreview({
    required this.candidateAmount,
    required this.priorEntry,
    required this.deltaAmount,
    required this.deltaPercent,
  });

  final double candidateAmount;
  final ValuationEntry? priorEntry;
  final double? deltaAmount;
  final double? deltaPercent;

  bool get hasPrior => priorEntry != null;
  bool get hasPercent => deltaPercent != null;

  /// Formats calm ledger preview copy, omitting `%` when no prior exists or
  /// when the prior valuation is `₹0`.
  String formatLabel() {
    final prior = priorEntry;
    if (prior == null || deltaAmount == null) {
      return 'First valuation · ${InrFormatter.format(candidateAmount)}';
    }

    final dateLabel = formatShortDate(prior.entryDate);
    final amountText = InrFormatter.format(deltaAmount!, withPlus: true);
    final pct = deltaPercent;
    if (pct == null) {
      return '$amountText since $dateLabel';
    }

    final roundedPct = roundToPaise(pct);
    final String pctText;
    if (roundedPct > 0) {
      pctText = '+${roundedPct.toStringAsFixed(2)}%';
    } else if (roundedPct < 0) {
      pctText = '${roundedPct.toStringAsFixed(2)}%';
    } else {
      pctText = '0.00%';
    }

    return '$amountText ($pctText) since $dateLabel';
  }

  @override
  bool operator ==(Object other) {
    return other is DeltaPreview &&
        other.candidateAmount == candidateAmount &&
        other.priorEntry == priorEntry &&
        other.deltaAmount == deltaAmount &&
        other.deltaPercent == deltaPercent;
  }

  @override
  int get hashCode => Object.hash(
        candidateAmount,
        priorEntry,
        deltaAmount,
        deltaPercent,
      );
}

/// Pure-Dart stateless carry-forward & archive-cutoff domain engine (`INV-3`,
/// `AD-2`, `AD-4`).
class PortfolioAggregator {
  const PortfolioAggregator();

  /// Computes a live [DeltaPreview] comparing [candidateAmount] against the
  /// latest entry for [categoryId] strictly preceding
  /// `(targetDate, referenceCreatedAt, referenceId)`, optionally skipping
  /// [excludeEntryId] when editing an existing audit log entry.
  DeltaPreview computeDeltaPreview({
    required int categoryId,
    required List<ValuationEntry> entries,
    required String targetDate,
    required double candidateAmount,
    int? referenceCreatedAt,
    int? referenceId,
    int? excludeEntryId,
  }) {
    parseLocalDate(targetDate);
    final roundedCandidate = roundToPaise(candidateAmount);
    final effectiveCreatedAt =
        referenceCreatedAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

    ValuationEntry? prior;
    for (final entry in entries) {
      if (entry.categoryId != categoryId) continue;
      if (excludeEntryId != null && entry.id == excludeEntryId) continue;
      final dateCmp = entry.entryDate.compareTo(targetDate);
      if (dateCmp > 0) continue;
      if (dateCmp == 0 &&
          (entry.createdAt > effectiveCreatedAt ||
              (entry.createdAt == effectiveCreatedAt &&
                  (referenceId == null || entry.id >= referenceId)))) {
        continue;
      }

      if (prior == null || _compareEntryPriority(entry, prior) > 0) {
        prior = entry;
      }
    }

    if (prior == null) {
      return DeltaPreview(
        candidateAmount: roundedCandidate,
        priorEntry: null,
        deltaAmount: null,
        deltaPercent: null,
      );
    }

    final priorAmount = roundToPaise(prior.amount);
    final deltaAmount = roundToPaise(roundedCandidate - priorAmount);
    final double? deltaPercent =
        priorAmount > 0.0 ? (deltaAmount / priorAmount) * 100.0 : null;

    return DeltaPreview(
      candidateAmount: roundedCandidate,
      priorEntry: prior,
      deltaAmount: deltaAmount,
      deltaPercent: deltaPercent,
    );
  }

  /// Returns `true` when [category] is active on [asOfDate] (`archived_date`
  /// is null or strictly after [asOfDate]).
  static bool isCategoryActiveOnDate(Category category, String asOfDate) {
    final archivedDate = category.archivedDate;
    return archivedDate == null || archivedDate.compareTo(asOfDate) > 0;
  }

  /// Resolves the carry-forward winning entry for [categoryId] on [asOfDate]:
  /// the entry with `entry_date <= asOfDate` maximizing `(entryDate, createdAt, id)`.
  static ValuationEntry? resolveEffectiveEntry({
    required int categoryId,
    required List<ValuationEntry> entries,
    required String asOfDate,
  }) {
    ValuationEntry? best;
    for (final entry in entries) {
      if (entry.categoryId != categoryId) continue;
      if (entry.entryDate.compareTo(asOfDate) > 0) continue;

      if (best == null || _compareEntryPriority(entry, best) > 0) {
        best = entry;
      }
    }
    return best;
  }

  static int _compareEntryPriority(ValuationEntry a, ValuationEntry b) {
    final dateCmp = a.entryDate.compareTo(b.entryDate);
    if (dateCmp != 0) return dateCmp;

    final createdCmp = a.createdAt.compareTo(b.createdAt);
    if (createdCmp != 0) return createdCmp;

    return a.id.compareTo(b.id);
  }

  /// Evaluates the full portfolio snapshot as of calendar date [asOfDate]
  /// (`YYYY-MM-DD`), carrying forward each active category's latest entry
  /// and excluding categories with `archived_date <= asOfDate`.
  DashboardSnapshot evaluateOnDate({
    required List<Category> categories,
    required List<ValuationEntry> entries,
    required String asOfDate,
  }) {
    parseLocalDate(asOfDate);

    final entriesByCategory = <int, List<ValuationEntry>>{};
    for (final entry in entries) {
      entriesByCategory.putIfAbsent(entry.categoryId, () => []).add(entry);
    }

    var liquidSum = 0.0;
    var lockedSum = 0.0;
    final items = <CategoryDashboardItem>[];

    for (final category in categories) {
      if (!isCategoryActiveOnDate(category, asOfDate)) {
        continue;
      }

      final categoryEntries = entriesByCategory[category.id] ?? const [];
      final latestEntry = resolveEffectiveEntry(
        categoryId: category.id,
        entries: categoryEntries,
        asOfDate: asOfDate,
      );
      final effectiveAmount =
          latestEntry != null ? roundToPaise(latestEntry.amount) : 0.0;

      if (category.liquidity == LiquidityType.liquid) {
        liquidSum += effectiveAmount;
      } else {
        lockedSum += effectiveAmount;
      }

      items.add(
        CategoryDashboardItem(
          category: category,
          effectiveAmount: effectiveAmount,
          latestEntry: latestEntry,
          stalenessLabel: formatStalenessBadge(latestEntry?.entryDate, asOfDate),
        ),
      );
    }

    final liquidTotal = roundToPaise(liquidSum);
    final lockedTotal = roundToPaise(lockedSum);
    final totalWorth = roundToPaise(liquidTotal + lockedTotal);

    return DashboardSnapshot(
      asOfDate: asOfDate,
      totalWorth: totalWorth,
      liquidTotal: liquidTotal,
      lockedTotal: lockedTotal,
      categories: items,
      totalCategoryCount: categories.length,
    );
  }

  /// Computes the window-anchored actual-only Total Net Worth trend series
  /// across [range] ending on [today] (`INV-3`, `AD-4`, `FR-10`).
  TrendSeries computePortfolioSeries({
    required List<Category> categories,
    required List<ValuationEntry> entries,
    required TrendRange range,
    required String today,
  }) {
    parseLocalDate(today);
    final categoryIds = categories.map((c) => c.id).toSet();
    final relevantEntries = entries
        .where(
          (e) =>
              categoryIds.contains(e.categoryId) &&
              e.entryDate.compareTo(today) <= 0,
        )
        .toList();
    final archiveDates = categories
        .map((c) => c.archivedDate)
        .whereType<String>();

    return _buildSeries(
      relevantEntries: relevantEntries,
      archiveCutoffDates: archiveDates,
      range: range,
      today: today,
      evaluateAtDate: (date) => evaluateOnDate(
        categories: categories,
        entries: relevantEntries,
        asOfDate: date,
      ).totalWorth,
    );
  }

  /// Computes the window-anchored actual-only trend series for a single
  /// [category] across [range] ending on [today] (`INV-3`, `AD-4`, `FR-10`).
  TrendSeries computeCategorySeries({
    required Category category,
    required List<ValuationEntry> entries,
    required TrendRange range,
    required String today,
  }) {
    parseLocalDate(today);
    final relevantEntries = entries
        .where(
          (e) =>
              e.categoryId == category.id &&
              e.entryDate.compareTo(today) <= 0,
        )
        .toList();
    final archiveDates =
        category.archivedDate != null ? [category.archivedDate!] : const <String>[];

    return _buildSeries(
      relevantEntries: relevantEntries,
      archiveCutoffDates: archiveDates,
      range: range,
      today: today,
      evaluateAtDate: (date) {
        if (!isCategoryActiveOnDate(category, date)) {
          return 0.0;
        }
        final entry = resolveEffectiveEntry(
          categoryId: category.id,
          entries: relevantEntries,
          asOfDate: date,
        );
        return entry != null ? roundToPaise(entry.amount) : 0.0;
      },
    );
  }

  TrendSeries _buildSeries({
    required List<ValuationEntry> relevantEntries,
    required Iterable<String> archiveCutoffDates,
    required TrendRange range,
    required String today,
    required double Function(String date) evaluateAtDate,
  }) {
    final months = range.months;
    if (relevantEntries.isEmpty) {
      final emptyStart =
          months != null ? subtractCalendarMonths(today, months) : today;
      return TrendSeries(
        range: range,
        windowStart: emptyStart,
        windowEnd: today,
        points: const [],
        distinctEntryDateCount: 0,
      );
    }

    String earliestEntryDate = relevantEntries.first.entryDate;
    for (final entry in relevantEntries.skip(1)) {
      if (entry.entryDate.compareTo(earliestEntryDate) < 0) {
        earliestEntryDate = entry.entryDate;
      }
    }

    final windowStart = months != null
        ? subtractCalendarMonths(today, months)
        : earliestEntryDate;

    final sampleDates = SplayTreeSet<String>()
      ..add(windowStart)
      ..add(today);
    final distinctEntryDatesInWindow = <String>{};

    for (final entry in relevantEntries) {
      final d = entry.entryDate;
      if (d.compareTo(windowStart) >= 0 && d.compareTo(today) <= 0) {
        distinctEntryDatesInWindow.add(d);
        sampleDates.add(d);
      }
    }

    for (final archiveDate in archiveCutoffDates) {
      if (archiveDate.compareTo(windowStart) > 0 &&
          archiveDate.compareTo(today) <= 0) {
        sampleDates.add(archiveDate);
      }
    }

    final points = <TrendPoint>[
      for (final date in sampleDates)
        TrendPoint(
          date: date,
          value: roundToPaise(evaluateAtDate(date)),
          dayOffset: daysBetweenCalendarDates(windowStart, date).toDouble(),
        ),
    ];

    return TrendSeries(
      range: range,
      windowStart: windowStart,
      windowEnd: today,
      points: points,
      distinctEntryDateCount: distinctEntryDatesInWindow.length,
    );
  }
}
