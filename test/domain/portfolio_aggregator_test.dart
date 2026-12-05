import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/data/repositories/valuation_repository.dart';
import 'package:fintrack/domain/portfolio/portfolio_aggregator.dart';
import 'package:flutter_test/flutter_test.dart';

Category _cat({
  required int id,
  required String name,
  required LiquidityType liquidity,
  String? archivedDate,
}) {
  return Category(
    id: id,
    name: name,
    liquidity: liquidity,
    archivedDate: archivedDate,
    createdAt: 1000 + id,
    updatedAt: 1000 + id,
  );
}

ValuationEntry _entry({
  required int id,
  required int categoryId,
  required double amount,
  required String entryDate,
  int createdAt = 1000,
}) {
  return ValuationEntry(
    id: id,
    categoryId: categoryId,
    amount: amount,
    entryDate: entryDate,
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

void main() {
  const aggregator = PortfolioAggregator();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('PortfolioAggregator.evaluateOnDate', () {
    test('fresh seeded state with zero entries returns zero totals and "No entries yet"', () {
      final categories = [
        _cat(id: 1, name: 'Fixed Deposit', liquidity: LiquidityType.liquid),
        _cat(id: 2, name: 'Stock', liquidity: LiquidityType.liquid),
        _cat(id: 3, name: 'Mutual Fund', liquidity: LiquidityType.liquid),
        _cat(id: 4, name: 'PPF', liquidity: LiquidityType.locked),
      ];

      final snapshot = aggregator.evaluateOnDate(
        categories: categories,
        entries: const [],
        asOfDate: '2026-12-02',
      );

      expect(snapshot.totalWorth, 0.0);
      expect(snapshot.liquidTotal, 0.0);
      expect(snapshot.lockedTotal, 0.0);
      expect(snapshot.liquidFraction, 0.0);
      expect(snapshot.lockedFraction, 0.0);
      expect(snapshot.hasAnyEntries, isFalse);
      expect(snapshot.allCategoriesArchived, isFalse);
      expect(snapshot.categories.length, 4);
      for (final item in snapshot.categories) {
        expect(item.effectiveAmount, 0.0);
        expect(item.latestEntry, isNull);
        expect(item.stalenessLabel, 'No entries yet');
      }
    });

    test('carries forward staggered category valuations accurately across dates', () {
      final categories = [
        _cat(id: 1, name: 'Fixed Deposit', liquidity: LiquidityType.liquid),
        _cat(id: 2, name: 'Stock', liquidity: LiquidityType.liquid),
        _cat(id: 3, name: 'Mutual Fund', liquidity: LiquidityType.liquid),
        _cat(id: 4, name: 'PPF', liquidity: LiquidityType.locked),
      ];
      final entries = [
        _entry(id: 1, categoryId: 2, amount: 500000.0, entryDate: '2026-11-28'),
        _entry(id: 2, categoryId: 4, amount: 200000.0, entryDate: '2026-11-10'),
      ];

      final dec02 = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-12-02',
      );
      expect(dec02.totalWorth, 700000.0);
      expect(dec02.liquidTotal, 500000.0);
      expect(dec02.lockedTotal, 200000.0);
      expect(dec02.hasAnyEntries, isTrue);

      final stockDec =
          dec02.categories.firstWhere((c) => c.category.name == 'Stock');
      expect(stockDec.effectiveAmount, 500000.0);
      expect(stockDec.stalenessLabel, 'Updated 4d ago');

      final ppfDec =
          dec02.categories.firstWhere((c) => c.category.name == 'PPF');
      expect(ppfDec.effectiveAmount, 200000.0);
      expect(ppfDec.stalenessLabel, 'Updated 22d ago');

      final nov20 = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-11-20',
      );
      expect(nov20.totalWorth, 200000.0);
      expect(nov20.liquidTotal, 0.0);
      expect(nov20.lockedTotal, 200000.0);

      final stockNov =
          nov20.categories.firstWhere((c) => c.category.name == 'Stock');
      expect(stockNov.effectiveAmount, 0.0);
      expect(stockNov.stalenessLabel, 'No entries yet');
    });

    test('resolves same-day multiple entries by latest created_at then id', () {
      final categories = [
        _cat(id: 1, name: 'Stock', liquidity: LiquidityType.liquid),
      ];

      final entries = [
        _entry(
          id: 2,
          categoryId: 1,
          amount: 450000.0,
          entryDate: '2026-12-02',
          createdAt: 2000,
        ),
        _entry(
          id: 1,
          categoryId: 1,
          amount: 420000.0,
          entryDate: '2026-12-02',
          createdAt: 1000,
        ),
        // Same date & same createdAt -> higher id wins deterministically.
        _entry(
          id: 3,
          categoryId: 1,
          amount: 460000.0,
          entryDate: '2026-12-02',
          createdAt: 2000,
        ),
      ];

      final snapshot = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-12-02',
      );

      expect(snapshot.totalWorth, 460000.0);
      expect(snapshot.categories.single.latestEntry?.id, 3);
      expect(snapshot.categories.single.stalenessLabel, 'Updated today');
    });

    test('respects archive cutoff boundary inclusive of archived_date (INV-3)', () {
      final categories = [
        _cat(
          id: 1,
          name: 'Fixed Deposit',
          liquidity: LiquidityType.liquid,
          archivedDate: '2026-11-15',
        ),
      ];
      final entries = [
        _entry(id: 1, categoryId: 1, amount: 300000.0, entryDate: '2026-10-01'),
      ];

      final onNov01 = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-11-01',
      );
      expect(onNov01.totalWorth, 300000.0);
      expect(onNov01.categories.length, 1);

      final onNov15 = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-11-15',
      );
      expect(onNov15.totalWorth, 0.0);
      expect(onNov15.categories, isEmpty);
      expect(onNov15.allCategoriesArchived, isTrue);

      final onDec02 = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-12-02',
      );
      expect(onDec02.totalWorth, 0.0);
      expect(onDec02.categories, isEmpty);
      expect(onDec02.allCategoriesArchived, isTrue);
    });

    test('normalizes floating-point sums with roundToPaise (AD-2)', () {
      final categories = [
        _cat(id: 1, name: 'A', liquidity: LiquidityType.liquid),
        _cat(id: 2, name: 'B', liquidity: LiquidityType.liquid),
        _cat(id: 3, name: 'C', liquidity: LiquidityType.locked),
      ];
      final entries = [
        _entry(id: 1, categoryId: 1, amount: 0.1, entryDate: '2026-12-01'),
        _entry(id: 2, categoryId: 2, amount: 0.2, entryDate: '2026-12-01'),
        _entry(id: 3, categoryId: 3, amount: 12540000.5, entryDate: '2026-12-01'),
      ];

      final snapshot = aggregator.evaluateOnDate(
        categories: categories,
        entries: entries,
        asOfDate: '2026-12-02',
      );

      expect(snapshot.liquidTotal, 0.3);
      expect(snapshot.lockedTotal, 12540000.5);
      expect(snapshot.totalWorth, 12540000.8);
    });
  });

  group('PortfolioAggregator.computeDeltaPreview', () {
    test('computes rounded delta and percentage against chronologically preceding entry', () {
      final entries = [
        _entry(
          id: 1,
          categoryId: 1,
          amount: 420000.0,
          entryDate: '2026-11-14',
          createdAt: 1000,
        ),
        // Entry for another category must be ignored.
        _entry(
          id: 2,
          categoryId: 2,
          amount: 999999.0,
          entryDate: '2026-11-30',
          createdAt: 1001,
        ),
      ];

      final preview = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-12-02',
        candidateAmount: 445000.34,
        referenceCreatedAt: 2000,
      );

      expect(preview.hasPrior, isTrue);
      expect(preview.hasPercent, isTrue);
      expect(preview.priorEntry?.id, 1);
      expect(preview.deltaAmount, 25000.34);
      expect(preview.deltaPercent, closeTo(5.95246, 0.001));
      expect(preview.formatLabel(), '+₹25,000.34 (+5.95%) since 14 Nov');
    });

    test('computes negative delta cleanly when valuation drops', () {
      final entries = [
        _entry(
          id: 1,
          categoryId: 1,
          amount: 420000.0,
          entryDate: '2026-11-14',
          createdAt: 1000,
        ),
      ];

      final preview = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-12-02',
        candidateAmount: 400000.0,
        referenceCreatedAt: 2000,
      );

      expect(preview.deltaAmount, -20000.0);
      expect(preview.formatLabel(), '-₹20,000 (-4.76%) since 14 Nov');
    });

    test('omits percentage when no prior entry exists or prior amount is ₹0', () {
      final noPrior = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: const [],
        targetDate: '2026-12-02',
        candidateAmount: 150000.0,
        referenceCreatedAt: 2000,
      );

      expect(noPrior.hasPrior, isFalse);
      expect(noPrior.hasPercent, isFalse);
      expect(noPrior.deltaAmount, isNull);
      expect(noPrior.deltaPercent, isNull);
      expect(noPrior.formatLabel(), 'First valuation · ₹1,50,000');

      final zeroPrior = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: [
          _entry(
            id: 1,
            categoryId: 1,
            amount: 0.0,
            entryDate: '2026-11-14',
            createdAt: 1000,
          ),
        ],
        targetDate: '2026-12-02',
        candidateAmount: 25000.0,
        referenceCreatedAt: 2000,
      );

      expect(zeroPrior.hasPrior, isTrue);
      expect(zeroPrior.hasPercent, isFalse);
      expect(zeroPrior.deltaAmount, 25000.0);
      expect(zeroPrior.deltaPercent, isNull);
      expect(zeroPrior.formatLabel(), '+₹25,000 since 14 Nov');
    });

    test('respects targetDate backdating and same-day createdAt tie-breaker', () {
      final entries = [
        _entry(
          id: 1,
          categoryId: 1,
          amount: 100000.0,
          entryDate: '2026-07-10',
          createdAt: 1000,
        ),
        _entry(
          id: 2,
          categoryId: 1,
          amount: 200000.0,
          entryDate: '2026-11-01',
          createdAt: 2000,
        ),
        _entry(
          id: 3,
          categoryId: 1,
          amount: 250000.0,
          entryDate: '2026-12-02',
          createdAt: 3000,
        ),
        _entry(
          id: 4,
          categoryId: 1,
          amount: 275000.0,
          entryDate: '2026-12-02',
          createdAt: 5000,
        ),
      ];

      // Backdating to 2026-08-15 compares against 2026-07-10, ignoring Nov/Dec.
      final backdated = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-08-15',
        candidateAmount: 150000.0,
        referenceCreatedAt: 9999,
      );
      expect(backdated.priorEntry?.id, 1);
      expect(backdated.formatLabel(), '+₹50,000 (+50.00%) since 10 Jul');

      // Backdating before earliest entry yields First valuation.
      final earliest = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-06-01',
        candidateAmount: 80000.0,
        referenceCreatedAt: 9999,
      );
      expect(earliest.hasPrior, isFalse);
      expect(earliest.formatLabel(), 'First valuation · ₹80,000');

      // Same-day preview at referenceCreatedAt=4000 compares against createdAt=3000 (<4000), ignoring 5000.
      final sameDay = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-12-02',
        candidateAmount: 260000.0,
        referenceCreatedAt: 4000,
      );
      expect(sameDay.priorEntry?.id, 3);
      expect(sameDay.formatLabel(), '+₹10,000 (+4.00%) since 2 Dec');
    });

    test('skips excludeEntryId when editing an existing audit log entry', () {
      final entries = [
        _entry(
          id: 1,
          categoryId: 1,
          amount: 100000.0,
          entryDate: '2026-11-10',
          createdAt: 1000,
        ),
        _entry(
          id: 2,
          categoryId: 1,
          amount: 150000.0,
          entryDate: '2026-11-20',
          createdAt: 2000,
        ),
        _entry(
          id: 3,
          categoryId: 1,
          amount: 160000.0,
          entryDate: '2026-11-20',
          createdAt: 3000,
        ),
      ];

      // Editing entry #3 on 2026-11-20 compares against same-day prior #2.
      final editLater = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-11-20',
        candidateAmount: 165000.0,
        referenceCreatedAt: 3000,
        excludeEntryId: 3,
      );
      expect(editLater.priorEntry?.id, 2);
      expect(editLater.deltaAmount, 15000.0);

      // Editing entry #2 on 2026-11-20 compares against #1 (and ignores #3).
      final editEarlier = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-11-20',
        candidateAmount: 120000.0,
        referenceCreatedAt: 2000,
        excludeEntryId: 2,
      );
      expect(editEarlier.priorEntry?.id, 1);
      expect(editEarlier.deltaAmount, 20000.0);

      // Editing entry #1 (earliest) yields First valuation.
      final editFirst = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-11-10',
        candidateAmount: 110000.0,
        referenceCreatedAt: 1000,
        excludeEntryId: 1,
      );
      expect(editFirst.hasPrior, isFalse);
    });

    test('breaks same-day identical createdAt ties by referenceId when editing', () {
      final entries = [
        _entry(
          id: 10,
          categoryId: 1,
          amount: 100000.0,
          entryDate: '2026-11-20',
          createdAt: 5000,
        ),
        _entry(
          id: 11,
          categoryId: 1,
          amount: 120000.0,
          entryDate: '2026-11-20',
          createdAt: 5000,
        ),
      ];

      // Editing higher-id #11 resolves lower-id #10 as its predecessor.
      final editHigher = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-11-20',
        candidateAmount: 130000.0,
        referenceCreatedAt: 5000,
        referenceId: 11,
        excludeEntryId: 11,
      );
      expect(editHigher.priorEntry?.id, 10);
      expect(editHigher.deltaAmount, 30000.0);

      // Editing lower-id #10 ignores higher-id #11 -> First valuation.
      final editLower = aggregator.computeDeltaPreview(
        categoryId: 1,
        entries: entries,
        targetDate: '2026-11-20',
        candidateAmount: 105000.0,
        referenceCreatedAt: 5000,
        referenceId: 10,
        excludeEntryId: 10,
      );
      expect(editLower.hasPrior, isFalse);
    });
  });

  group('PortfolioAggregator trend series', () {
    test('empty DB yields empty portfolio and category series', () {
      final cat = _cat(id: 1, name: 'Stock', liquidity: LiquidityType.liquid);

      for (final range in TrendRange.values) {
        final pSeries = aggregator.computePortfolioSeries(
          categories: [cat],
          entries: const [],
          range: range,
          today: '2026-12-02',
        );
        expect(pSeries.isEmpty, isTrue);
        expect(pSeries.hasPlottableTrend, isFalse);
        expect(pSeries.distinctEntryDateCount, 0);

        final cSeries = aggregator.computeCategorySeries(
          category: cat,
          entries: const [],
          range: range,
          today: '2026-12-02',
        );
        expect(cSeries.isEmpty, isTrue);
        expect(cSeries.hasPlottableTrend, isFalse);
      }
    });

    test('anchors windows with carry-forward, sparse multi-year All, and archive cutoffs', () {
      final categories = [
        _cat(
          id: 1,
          name: 'Fixed Deposit',
          liquidity: LiquidityType.liquid,
          archivedDate: '2026-11-15',
        ),
        _cat(id: 2, name: 'Stock', liquidity: LiquidityType.liquid),
        _cat(id: 3, name: 'PPF', liquidity: LiquidityType.locked),
      ];

      final entries = [
        // 2024-05-10: FD = 3,00,000
        _entry(id: 1, categoryId: 1, amount: 300000.0, entryDate: '2024-05-10', createdAt: 100),
        // 2026-03-10: Stock = 4,00,000
        _entry(id: 2, categoryId: 2, amount: 400000.0, entryDate: '2026-03-10', createdAt: 200),
        // 2026-08-20: PPF = 2,00,000
        _entry(id: 3, categoryId: 3, amount: 200000.0, entryDate: '2026-08-20', createdAt: 300),
        // 2026-11-28: Stock same-day collapse (450k vs 500k)
        _entry(id: 4, categoryId: 2, amount: 450000.0, entryDate: '2026-11-28', createdAt: 400),
        _entry(id: 5, categoryId: 2, amount: 500000.0, entryDate: '2026-11-28', createdAt: 500),
        // 2026-12-01: PPF = 2,20,000
        _entry(id: 6, categoryId: 3, amount: 220000.0, entryDate: '2026-12-01', createdAt: 600),
      ];

      // 1M window: 2026-11-02 -> 2026-12-02
      // On 2026-11-02 (windowStart): FD=300k, Stock=400k, PPF=200k => 900k
      // On 2026-11-15 (FD archived): FD=0, Stock=400k, PPF=200k => 600k
      // On 2026-11-28: Stock=500k, PPF=200k => 700k
      // On 2026-12-01: Stock=500k, PPF=220k => 720k
      // On 2026-12-02 (today): 720k
      final oneMonth = aggregator.computePortfolioSeries(
        categories: categories,
        entries: entries,
        range: TrendRange.oneMonth,
        today: '2026-12-02',
      );
      expect(oneMonth.windowStart, '2026-11-02');
      expect(oneMonth.windowEnd, '2026-12-02');
      expect(oneMonth.distinctEntryDateCount, 2);
      expect(oneMonth.hasPlottableTrend, isTrue);
      expect(
        oneMonth.points.map((p) => (p.date, p.value)).toList(),
        [
          ('2026-11-02', 900000.0),
          ('2026-11-15', 600000.0),
          ('2026-11-28', 700000.0),
          ('2026-12-01', 720000.0),
          ('2026-12-02', 720000.0),
        ],
      );

      // 3M window: 2026-09-02 -> 2026-12-02
      final threeMonths = aggregator.computePortfolioSeries(
        categories: categories,
        entries: entries,
        range: TrendRange.threeMonths,
        today: '2026-12-02',
      );
      expect(threeMonths.windowStart, '2026-09-02');
      expect(threeMonths.points.first.value, 900000.0);

      // 6M window: 2026-06-02 -> 2026-12-02 (includes 2026-08-20 PPF entry)
      final sixMonths = aggregator.computePortfolioSeries(
        categories: categories,
        entries: entries,
        range: TrendRange.sixMonths,
        today: '2026-12-02',
      );
      expect(sixMonths.windowStart, '2026-06-02');
      expect(sixMonths.distinctEntryDateCount, 3);
      expect(sixMonths.points.first.value, 700000.0);

      // 1Y window: 2025-12-02 -> 2026-12-02 (starts with FD=300k)
      final oneYear = aggregator.computePortfolioSeries(
        categories: categories,
        entries: entries,
        range: TrendRange.oneYear,
        today: '2026-12-02',
      );
      expect(oneYear.windowStart, '2025-12-02');
      expect(oneYear.distinctEntryDateCount, 4);
      expect(oneYear.points.first.value, 300000.0);

      // All window: multi-year sparse points from 2024-05-10 -> 2026-12-02 (7 points, not ~936 daily points)
      final allSeries = aggregator.computePortfolioSeries(
        categories: categories,
        entries: entries,
        range: TrendRange.all,
        today: '2026-12-02',
      );
      expect(allSeries.windowStart, '2024-05-10');
      expect(allSeries.distinctEntryDateCount, 5);
      expect(allSeries.points.length, 7);
      expect(allSeries.points.first.value, 300000.0);
      expect(allSeries.points.last.value, 720000.0);
    });

    test('treats < 2 distinct entry dates in window (including multiple same-day entries) as non-plottable', () {
      final cat = _cat(id: 1, name: 'Stock', liquidity: LiquidityType.liquid);
      final entries = [
        _entry(id: 1, categoryId: 1, amount: 420000.0, entryDate: '2026-11-14', createdAt: 100),
        _entry(id: 2, categoryId: 1, amount: 430000.0, entryDate: '2026-11-14', createdAt: 200),
      ];

      final series = aggregator.computeCategorySeries(
        category: cat,
        entries: entries,
        range: TrendRange.oneMonth,
        today: '2026-12-02',
      );
      expect(series.distinctEntryDateCount, 1);
      expect(series.hasPlottableTrend, isFalse);
      expect(series.latestValue, 430000.0);
    });

    test('handles flat non-zero curve across 2+ distinct dates cleanly', () {
      final cat = _cat(id: 1, name: 'Fixed Deposit', liquidity: LiquidityType.liquid);
      final entries = [
        _entry(id: 1, categoryId: 1, amount: 420000.0, entryDate: '2026-10-15', createdAt: 100),
        _entry(id: 2, categoryId: 1, amount: 420000.0, entryDate: '2026-11-20', createdAt: 200),
      ];

      final series = aggregator.computeCategorySeries(
        category: cat,
        entries: entries,
        range: TrendRange.all,
        today: '2026-12-02',
      );
      expect(series.distinctEntryDateCount, 2);
      expect(series.hasPlottableTrend, isTrue);
      expect(series.points.every((p) => p.value == 420000.0), isTrue);
    });
  });

  group('Drift stream integration', () {
    late AppDatabase db;
    late CategoryRepository categoryRepo;
    late ValuationRepository valuationRepo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      categoryRepo = CategoryRepository(db);
      valuationRepo = ValuationRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('evaluates live Drift category and valuation streams across archive/unarchive', () async {
      final categories = await categoryRepo.watchAllCategories().first;
      final stock = categories.firstWhere((c) => c.name == 'Stock');
      final ppf = categories.firstWhere((c) => c.name == 'PPF');

      await db.into(db.valuationEntries).insert(
            ValuationEntriesCompanion.insert(
              categoryId: stock.id,
              amount: 500000.0,
              entryDate: '2026-11-28',
              createdAt: 1000,
              updatedAt: 1000,
            ),
          );
      await db.into(db.valuationEntries).insert(
            ValuationEntriesCompanion.insert(
              categoryId: ppf.id,
              amount: 200000.0,
              entryDate: '2026-11-10',
              createdAt: 1001,
              updatedAt: 1001,
            ),
          );

      var allCats = await categoryRepo.watchAllCategories().first;
      var allEntries = await valuationRepo.watchAllEntries().first;
      var snapshot = aggregator.evaluateOnDate(
        categories: allCats,
        entries: allEntries,
        asOfDate: '2026-12-02',
      );
      expect(snapshot.totalWorth, 700000.0);
      expect(snapshot.liquidTotal, 500000.0);
      expect(snapshot.lockedTotal, 200000.0);

      // Archive Stock on 2026-12-01 -> excluded on 2026-12-02, preserved on 2026-11-30.
      await categoryRepo.archiveCategory(stock.id, archiveDate: '2026-12-01');
      allCats = await categoryRepo.watchAllCategories().first;
      allEntries = await valuationRepo.watchAllEntries().first;

      final afterArchiveDec02 = aggregator.evaluateOnDate(
        categories: allCats,
        entries: allEntries,
        asOfDate: '2026-12-02',
      );
      expect(afterArchiveDec02.totalWorth, 200000.0);
      expect(afterArchiveDec02.categories.length, 3);

      final afterArchiveNov30 = aggregator.evaluateOnDate(
        categories: allCats,
        entries: allEntries,
        asOfDate: '2026-11-30',
      );
      expect(afterArchiveNov30.totalWorth, 700000.0);
      expect(afterArchiveNov30.categories.length, 4);

      // Unarchive Stock -> restored immediately.
      await categoryRepo.unarchiveCategory(stock.id);
      allCats = await categoryRepo.watchAllCategories().first;
      final afterUnarchive = aggregator.evaluateOnDate(
        categories: allCats,
        entries: allEntries,
        asOfDate: '2026-12-02',
      );
      expect(afterUnarchive.totalWorth, 700000.0);
      expect(afterUnarchive.categories.length, 4);
    });
  });
}
