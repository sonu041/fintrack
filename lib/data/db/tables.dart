import 'package:drift/drift.dart';

/// Classification of an asset category for liquidity reporting.
enum LiquidityType {
  liquid,
  locked,
}

/// Asset categories managed by the user (seeded on first launch).
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  TextColumn get liquidity => textEnum<LiquidityType>()();

  TextColumn get iconKey => text().nullable()();

  TextColumn get colorHex => text().nullable()();

  /// Normalized local calendar date (`YYYY-MM-DD`) when archived, or null.
  TextColumn get archivedDate => text().nullable()();

  /// UTC epoch milliseconds when created.
  IntColumn get createdAt => integer()();

  /// UTC epoch milliseconds when last updated.
  IntColumn get updatedAt => integer()();
}

/// Timestamped absolute portfolio valuations per category.
class ValuationEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.restrict)();

  // Drift's code generator reads this DSL expression statically.
  // ignore: recursive_getters
  RealColumn get amount => real().check(amount.isBiggerOrEqualValue(0.0))();

  /// Normalized local calendar date (`YYYY-MM-DD`) of the valuation.
  TextColumn get entryDate => text()();

  /// UTC epoch milliseconds tie-breaker for same-date entries.
  IntColumn get createdAt => integer()();

  /// UTC epoch milliseconds when last updated.
  IntColumn get updatedAt => integer()();
}
