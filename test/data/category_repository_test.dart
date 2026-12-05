import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = CategoryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds 4 starter categories on empty DB creation', () async {
    final active = await repo.watchActiveCategories().first;
    expect(active.map((e) => e.category.name).toList(), [
      'Fixed Deposit',
      'Stock',
      'Mutual Fund',
      'PPF',
    ]);
    expect(active.map((e) => e.category.liquidity).toList(), [
      LiquidityType.liquid,
      LiquidityType.liquid,
      LiquidityType.liquid,
      LiquidityType.locked,
    ]);
    expect(active.every((e) => e.entryCount == 0), isTrue);

    final archived = await repo.watchArchivedCategories().first;
    expect(archived, isEmpty);
  });

  test('creates and edits dynamic categories and trims names', () async {
    final created = await repo.createCategory(
      name: '  Sovereign Gold  ',
      liquidity: LiquidityType.locked,
      iconKey: 'diamond',
      colorHex: '#B45309',
    );
    expect(created.name, 'Sovereign Gold');
    expect(created.liquidity, LiquidityType.locked);
    expect(created.iconKey, 'diamond');
    expect(created.colorHex, '#B45309');

    var active = await repo.watchActiveCategories().first;
    expect(active.any((e) => e.category.name == 'Sovereign Gold'), isTrue);

    final updated = await repo.updateCategory(
      id: created.id,
      name: '  Sovereign Gold Bond  ',
      liquidity: LiquidityType.liquid,
      iconKey: null,
      colorHex: '#0F766E',
    );
    expect(updated.name, 'Sovereign Gold Bond');
    expect(updated.liquidity, LiquidityType.liquid);
    expect(updated.iconKey, isNull);
    expect(updated.updatedAt, greaterThanOrEqualTo(created.updatedAt));

    active = await repo.watchActiveCategories().first;
    expect(active.any((e) => e.category.name == 'Sovereign Gold Bond'), isTrue);
  });

  test('rejects blank names and case-insensitive duplicate active names', () async {
    await expectLater(
      () => repo.createCategory(
        name: '   ',
        liquidity: LiquidityType.liquid,
      ),
      throwsA(isA<CategoryValidationException>()),
    );

    await expectLater(
      () => repo.createCategory(
        name: ' fixed deposit ',
        liquidity: LiquidityType.liquid,
      ),
      throwsA(isA<DuplicateCategoryNameException>()),
    );

    final active = await repo.watchActiveCategories().first;
    expect(active.length, 4);

    final stock = active.firstWhere((e) => e.category.name == 'Stock').category;
    await expectLater(
      () => repo.updateCategory(
        id: stock.id,
        name: 'MUTUAL FUND',
        liquidity: LiquidityType.liquid,
      ),
      throwsA(isA<DuplicateCategoryNameException>()),
    );

    // Updating a category with a casing change of its own name is permitted.
    final renamedSelf = await repo.updateCategory(
      id: stock.id,
      name: 'stock',
      liquidity: stock.liquidity,
      iconKey: stock.iconKey,
      colorHex: stock.colorHex,
    );
    expect(renamedSelf.name, 'stock');
  });

  test('SQLite partial unique index enforces active CI uniqueness at DB layer', () async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await expectLater(
      () => db.into(db.categories).insert(
            CategoriesCompanion.insert(
              name: 'FIXED DEPOSIT',
              liquidity: LiquidityType.liquid,
              createdAt: now,
              updatedAt: now,
            ),
          ),
      throwsException,
    );
  });

  test('archive preserves valuation_entries and allows reusing archived name', () async {
    final activeBefore = await repo.watchActiveCategories().first;
    final fd = activeBefore
        .firstWhere((e) => e.category.name == 'Fixed Deposit')
        .category;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.into(db.valuationEntries).insert(
          ValuationEntriesCompanion.insert(
            categoryId: fd.id,
            amount: 420000.0,
            entryDate: '2026-12-01',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await repo.archiveCategory(fd.id, archiveDate: '2026-12-02');

    final activeAfter = await repo.watchActiveCategories().first;
    expect(activeAfter.any((e) => e.category.id == fd.id), isFalse);

    final archived = await repo.watchArchivedCategories().first;
    expect(archived.length, 1);
    expect(archived.first.category.id, fd.id);
    expect(archived.first.category.archivedDate, '2026-12-02');
    expect(archived.first.entryCount, 1);

    // Valuation entry remains intact in SQLite (INV-4).
    final entries = await (db.select(db.valuationEntries)
          ..where((v) => v.categoryId.equals(fd.id)))
        .get();
    expect(entries.length, 1);
    expect(entries.first.amount, 420000.0);

    // Creating a new active category with the same name as an archived one works.
    final replacement = await repo.createCategory(
      name: 'Fixed Deposit',
      liquidity: LiquidityType.liquid,
    );
    expect(replacement.id, isNot(fd.id));
  });

  test('unarchive restores category or throws collision until renamed', () async {
    final active = await repo.watchActiveCategories().first;
    final ppf = active.firstWhere((e) => e.category.name == 'PPF').category;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.into(db.valuationEntries).insert(
          ValuationEntriesCompanion.insert(
            categoryId: ppf.id,
            amount: 150000.0,
            entryDate: '2026-12-01',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await repo.archiveCategory(ppf.id, archiveDate: '2026-12-02');

    // Simple unarchive succeeds when no active collision exists.
    await repo.unarchiveCategory(ppf.id);
    var activeNow = await repo.watchActiveCategories().first;
    expect(activeNow.any((e) => e.category.id == ppf.id), isTrue);

    // Archive again, create active "ppf", then verify unarchive collision & rename.
    await repo.archiveCategory(ppf.id, archiveDate: '2026-12-02');
    await repo.createCategory(name: 'ppf', liquidity: LiquidityType.locked);

    await expectLater(
      () => repo.unarchiveCategory(ppf.id),
      throwsA(isA<CategoryUnarchiveCollisionException>()),
    );

    await repo.unarchiveCategory(ppf.id, renamedTo: 'Old PPF');
    activeNow = await repo.watchActiveCategories().first;
    final restored = activeNow.firstWhere((e) => e.category.id == ppf.id);
    expect(restored.category.name, 'Old PPF');
    expect(restored.category.archivedDate, isNull);
    expect(restored.entryCount, 1);
  });

  test('foreign key RESTRICT prevents deleting category with valuation entries', () async {
    final active = await repo.watchActiveCategories().first;
    final stock = active.firstWhere((e) => e.category.name == 'Stock').category;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.into(db.valuationEntries).insert(
          ValuationEntriesCompanion.insert(
            categoryId: stock.id,
            amount: 100000.0,
            entryDate: '2026-12-01',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await expectLater(
      () => (db.delete(db.categories)..where((c) => c.id.equals(stock.id)))
          .go(),
      throwsException,
    );
  });
}
