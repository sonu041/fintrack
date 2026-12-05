import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/data/repositories/valuation_repository.dart';
import 'package:fintrack/domain/portfolio/portfolio_aggregator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late CategoryRepository categoryRepo;
  late ValuationRepository valuationRepo;
  late int stockId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    categoryRepo = CategoryRepository(db);
    valuationRepo = ValuationRepository(db);
    final categories = await categoryRepo.watchAllCategories().first;
    stockId = categories.firstWhere((c) => c.name == 'Stock').id;
  });

  tearDown(() async {
    await db.close();
  });

  group('ValuationRepository.addEntry', () {
    test('rounds amounts to 2 decimal places and permits exact ₹0', () async {
      final entry1 = await valuationRepo.addEntry(
        stockId,
        445000.335,
        '2026-12-02',
        todayDate: '2026-12-02',
      );
      expect(entry1.amount, 445000.34);
      expect(entry1.entryDate, '2026-12-02');
      expect(entry1.categoryId, stockId);

      final zeroEntry = await valuationRepo.addEntry(
        stockId,
        0.0,
        '2026-12-02',
        todayDate: '2026-12-02',
      );
      expect(zeroEntry.amount, 0.0);

      final entries =
          await valuationRepo.watchEntriesForCategory(stockId).first;
      expect(entries.length, 2);
    });

    test('preserves multiple same-day entries and backdated historical rows non-destructively', () async {
      final first = await valuationRepo.addEntry(
        stockId,
        420000.0,
        '2026-11-14',
        todayDate: '2026-12-02',
        createdAt: 1000,
      );
      final backdated = await valuationRepo.addEntry(
        stockId,
        350000.0,
        '2026-08-15',
        todayDate: '2026-12-02',
        createdAt: 2000,
      );
      final sameDayOne = await valuationRepo.addEntry(
        stockId,
        440000.0,
        '2026-12-02',
        todayDate: '2026-12-02',
        createdAt: 3000,
      );
      final sameDayTwo = await valuationRepo.addEntry(
        stockId,
        445000.0,
        '2026-12-02',
        todayDate: '2026-12-02',
        createdAt: 4000,
      );

      final all = await valuationRepo.watchAllEntries().first;
      expect(all.map((e) => e.id), [
        backdated.id,
        first.id,
        sameDayOne.id,
        sameDayTwo.id,
      ]);
      expect(all.map((e) => e.amount), [
        350000.0,
        420000.0,
        440000.0,
        445000.0,
      ]);

      final reverseForCat =
          await valuationRepo.watchEntriesForCategory(stockId).first;
      expect(reverseForCat.map((e) => e.id), [
        sameDayTwo.id,
        sameDayOne.id,
        first.id,
        backdated.id,
      ]);
    });

    test('rejects negative, NaN, infinite, malformed date, future date, and unknown category', () async {
      for (final invalidAmount in [-1.0, -0.01, double.nan, double.infinity, double.negativeInfinity]) {
        await expectLater(
          () => valuationRepo.addEntry(
            stockId,
            invalidAmount,
            '2026-12-02',
            todayDate: '2026-12-02',
          ),
          throwsA(isA<ValuationValidationException>()),
        );
      }

      await expectLater(
        () => valuationRepo.addEntry(
          stockId,
          1000.0,
          '2026-02-30',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationValidationException>()),
      );

      await expectLater(
        () => valuationRepo.addEntry(
          stockId,
          1000.0,
          '2026-12-03',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationValidationException>()),
      );

      await expectLater(
        () => valuationRepo.addEntry(
          999999,
          1000.0,
          '2026-12-02',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationValidationException>()),
      );

      final entries = await valuationRepo.watchAllEntries().first;
      expect(entries, isEmpty);
    });
  });

  group('ValuationRepository.updateEntry & deleteEntry', () {
    test('updates amount and entryDate with 2dp rounding while preserving createdAt and triggering reactive recalculation', () async {
      final created = await valuationRepo.addEntry(
        stockId,
        420000.0,
        '2026-11-14',
        todayDate: '2026-12-02',
        createdAt: 12345,
      );

      final stream = valuationRepo.watchEntriesForCategory(stockId);
      final emitted = <List<ValuationEntry>>[];
      final sub = stream.listen(emitted.add);
      await pumpEventQueue();

      final updated = await valuationRepo.updateEntry(
        created.id,
        445000.335,
        '2026-11-18',
        todayDate: '2026-12-02',
      );
      await pumpEventQueue();

      expect(updated.id, created.id);
      expect(updated.amount, 445000.34);
      expect(updated.entryDate, '2026-11-18');
      expect(updated.createdAt, 12345);
      expect(updated.updatedAt, greaterThanOrEqualTo(created.updatedAt));
      expect(emitted.last.single.amount, 445000.34);
      expect(emitted.last.single.entryDate, '2026-11-18');

      await sub.cancel();
    });

    test('validates negative, future date, and throws ValuationNotFoundException for missing entry id', () async {
      final created = await valuationRepo.addEntry(
        stockId,
        420000.0,
        '2026-11-14',
        todayDate: '2026-12-02',
      );

      await expectLater(
        () => valuationRepo.updateEntry(
          created.id,
          -10.0,
          '2026-11-14',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationValidationException>()),
      );

      await expectLater(
        () => valuationRepo.updateEntry(
          created.id,
          420000.0,
          '2026-12-03',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationValidationException>()),
      );

      await expectLater(
        () => valuationRepo.updateEntry(
          999999,
          420000.0,
          '2026-11-14',
          todayDate: '2026-12-02',
        ),
        throwsA(isA<ValuationNotFoundException>()),
      );
    });

    test('deletes entry reactively, restores ₹0 on last-entry removal, and throws ValuationNotFoundException when missing', () async {
      const aggregator = PortfolioAggregator();
      final e1 = await valuationRepo.addEntry(
        stockId,
        400000.0,
        '2026-11-10',
        todayDate: '2026-12-02',
        createdAt: 1000,
      );
      final e2 = await valuationRepo.addEntry(
        stockId,
        450000.0,
        '2026-11-28',
        todayDate: '2026-12-02',
        createdAt: 2000,
      );

      await valuationRepo.deleteEntry(e2.id);

      var cats = await categoryRepo.watchAllCategories().first;
      var entries = await valuationRepo.watchAllEntries().first;
      var snapshot = aggregator.evaluateOnDate(
        categories: cats,
        entries: entries,
        asOfDate: '2026-12-02',
      );
      expect(snapshot.totalWorth, 400000.0);

      await valuationRepo.deleteEntry(e1.id);
      entries = await valuationRepo.watchAllEntries().first;
      snapshot = aggregator.evaluateOnDate(
        categories: cats,
        entries: entries,
        asOfDate: '2026-12-02',
      );
      expect(entries, isEmpty);
      expect(snapshot.totalWorth, 0.0);
      expect(
        snapshot.categories.firstWhere((c) => c.category.id == stockId).stalenessLabel,
        'No entries yet',
      );

      await expectLater(
        () => valuationRepo.deleteEntry(e1.id),
        throwsA(isA<ValuationNotFoundException>()),
      );
    });
  });
}
