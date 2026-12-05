import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// Local SQLite database for FinTrack (AD-1).
@DriftDatabase(tables: [Categories, ValuationEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Creates an instance backed by an explicit [QueryExecutor] (e.g. in-memory).
  AppDatabase.forTesting(super.e);

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'fintrack_db',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onCreate: (Migrator m) async {
          await m.createAll();
          await customStatement(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_active_category_name_ci '
            'ON categories(LOWER(name)) WHERE archived_date IS NULL',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_entries_cat_date_created '
            'ON valuation_entries(category_id, entry_date, created_at)',
          );
          await _seedStarterCategoriesIfEmpty();
        },
      );

  Future<void> _seedStarterCategoriesIfEmpty() async {
    await transaction(() async {
      final existing = await (select(categories)..limit(1)).get();
      if (existing.isNotEmpty) {
        return;
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await batch((b) {
        b.insertAll(categories, [
          CategoriesCompanion.insert(
            name: 'Fixed Deposit',
            liquidity: LiquidityType.liquid,
            iconKey: const Value('account_balance'),
            colorHex: const Value('#0F766E'),
            createdAt: now,
            updatedAt: now,
          ),
          CategoriesCompanion.insert(
            name: 'Stock',
            liquidity: LiquidityType.liquid,
            iconKey: const Value('trending_up'),
            colorHex: const Value('#1D4ED8'),
            createdAt: now,
            updatedAt: now,
          ),
          CategoriesCompanion.insert(
            name: 'Mutual Fund',
            liquidity: LiquidityType.liquid,
            iconKey: const Value('pie_chart'),
            colorHex: const Value('#0E7490'),
            createdAt: now,
            updatedAt: now,
          ),
          CategoriesCompanion.insert(
            name: 'PPF',
            liquidity: LiquidityType.locked,
            iconKey: const Value('lock'),
            colorHex: const Value('#B45309'),
            createdAt: now,
            updatedAt: now,
          ),
        ]);
      });
    });
  }
}
