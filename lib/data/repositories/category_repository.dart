import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_utils.dart';
import '../db/app_database.dart';
import '../db/tables.dart';

/// Pairs a [Category] with its count of persisted [ValuationEntries].
@immutable
class CategoryWithEntryCount {
  const CategoryWithEntryCount({
    required this.category,
    required this.entryCount,
  });

  final Category category;
  final int entryCount;

  @override
  bool operator ==(Object other) {
    return other is CategoryWithEntryCount &&
        other.category == category &&
        other.entryCount == entryCount;
  }

  @override
  int get hashCode => Object.hash(category, entryCount);
}

/// Base exception for category domain failures.
sealed class CategoryException implements Exception {
  const CategoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when category input fails validation (e.g., blank name).
final class CategoryValidationException extends CategoryException {
  const CategoryValidationException(super.message);
}

/// Thrown when creating or renaming an active category collides case-insensitively
/// with an existing active category.
final class DuplicateCategoryNameException extends CategoryException {
  DuplicateCategoryNameException(this.name)
      : super('An active category named "$name" already exists.');

  final String name;
}

/// Thrown when unarchiving a category whose name collides case-insensitively
/// with a currently active category.
final class CategoryUnarchiveCollisionException extends CategoryException {
  CategoryUnarchiveCollisionException({
    required this.categoryId,
    required this.conflictingName,
  }) : super(
          'An active category named "$conflictingName" already exists. '
          'Rename to unarchive.',
        );

  final int categoryId;
  final String conflictingName;
}

/// Thrown when an operation targets a non-existent category ID.
final class CategoryNotFoundException extends CategoryException {
  CategoryNotFoundException(this.categoryId)
      : super('Category #$categoryId was not found.');

  final int categoryId;
}

/// Repository managing dynamic category CRUD, archiving, and reactive streams.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  /// Reactive stream of all categories (active and archived) ordered deterministically.
  Stream<List<Category>> watchAllCategories() {
    return (_db.select(_db.categories)
          ..orderBy([
            (c) => OrderingTerm.asc(c.createdAt),
            (c) => OrderingTerm.asc(c.id),
          ]))
        .watch();
  }

  /// Reactive stream of active (`archived_date IS NULL`) categories with entry counts.
  Stream<List<CategoryWithEntryCount>> watchActiveCategories() {
    return _watchCategories(archived: false);
  }

  /// Reactive stream of archived (`archived_date IS NOT NULL`) categories with entry counts.
  Stream<List<CategoryWithEntryCount>> watchArchivedCategories() {
    return _watchCategories(archived: true);
  }

  Stream<List<CategoryWithEntryCount>> _watchCategories({
    required bool archived,
  }) {
    final entryCountExpr = _db.valuationEntries.id.count();
    final query = _db.select(_db.categories).join([
      leftOuterJoin(
        _db.valuationEntries,
        _db.valuationEntries.categoryId.equalsExp(_db.categories.id),
      ),
    ]);

    if (archived) {
      query.where(_db.categories.archivedDate.isNotNull());
      query.orderBy([
        OrderingTerm.desc(_db.categories.archivedDate),
        OrderingTerm.desc(_db.categories.updatedAt),
        OrderingTerm.desc(_db.categories.id),
      ]);
    } else {
      query.where(_db.categories.archivedDate.isNull());
      query.orderBy([
        OrderingTerm.asc(_db.categories.createdAt),
        OrderingTerm.asc(_db.categories.id),
      ]);
    }

    query
      ..addColumns([entryCountExpr])
      ..groupBy([_db.categories.id]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final category = row.readTable(_db.categories);
        final count = row.read(entryCountExpr) ?? 0;
        return CategoryWithEntryCount(
          category: category,
          entryCount: count,
        );
      }).toList();
    });
  }

  /// Creates a new active category after trimming and validating uniqueness.
  Future<Category> createCategory({
    required String name,
    required LiquidityType liquidity,
    String? iconKey,
    String? colorHex,
  }) async {
    final trimmed = _requireValidName(name);

    return _db.transaction(() async {
      final conflict = await _findActiveNameConflict(trimmed);
      if (conflict != null) {
        throw DuplicateCategoryNameException(trimmed);
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      try {
        return await _db.into(_db.categories).insertReturning(
              CategoriesCompanion.insert(
                name: trimmed,
                liquidity: liquidity,
                iconKey: Value(iconKey),
                colorHex: Value(colorHex),
                createdAt: now,
                updatedAt: now,
              ),
            );
      } catch (error) {
        if (_isUniqueNameViolation(error)) {
          throw DuplicateCategoryNameException(trimmed);
        }
        rethrow;
      }
    });
  }

  /// Updates an existing category's metadata while enforcing active name uniqueness.
  Future<Category> updateCategory({
    required int id,
    required String name,
    required LiquidityType liquidity,
    String? iconKey,
    String? colorHex,
  }) async {
    final trimmed = _requireValidName(name);

    return _db.transaction(() async {
      final existing = await _findById(id);
      if (existing == null) {
        throw CategoryNotFoundException(id);
      }

      if (existing.archivedDate == null) {
        final conflict = await _findActiveNameConflict(trimmed, excludeId: id);
        if (conflict != null) {
          throw DuplicateCategoryNameException(trimmed);
        }
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      try {
        await (_db.update(_db.categories)..where((c) => c.id.equals(id)))
            .write(
          CategoriesCompanion(
            name: Value(trimmed),
            liquidity: Value(liquidity),
            iconKey: Value(iconKey),
            colorHex: Value(colorHex),
            updatedAt: Value(now),
          ),
        );
      } catch (error) {
        if (_isUniqueNameViolation(error)) {
          throw DuplicateCategoryNameException(trimmed);
        }
        rethrow;
      }

      return (await _findById(id))!;
    });
  }

  /// Non-destructively archives a category by setting `archived_date` (`INV-4`).
  ///
  /// Preserves all historical `valuation_entries` untouched.
  Future<void> archiveCategory(int id, {String? archiveDate}) async {
    final date = archiveDate ?? todayLocalDate();

    await _db.transaction(() async {
      final existing = await _findById(id);
      if (existing == null) {
        throw CategoryNotFoundException(id);
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(
          archivedDate: Value(date),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Restores an archived category to active status, optionally renaming it.
  ///
  /// Throws [CategoryUnarchiveCollisionException] if an active category already
  /// matches the target name case-insensitively.
  Future<void> unarchiveCategory(int id, {String? renamedTo}) async {
    await _db.transaction(() async {
      final existing = await _findById(id);
      if (existing == null) {
        throw CategoryNotFoundException(id);
      }

      final targetName = _requireValidName(renamedTo ?? existing.name);
      final conflict =
          await _findActiveNameConflict(targetName, excludeId: id);
      if (conflict != null) {
        throw CategoryUnarchiveCollisionException(
          categoryId: id,
          conflictingName: targetName,
        );
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      try {
        await (_db.update(_db.categories)..where((c) => c.id.equals(id)))
            .write(
          CategoriesCompanion(
            name: Value(targetName),
            archivedDate: const Value(null),
            updatedAt: Value(now),
          ),
        );
      } catch (error) {
        if (_isUniqueNameViolation(error)) {
          throw CategoryUnarchiveCollisionException(
            categoryId: id,
            conflictingName: targetName,
          );
        }
        rethrow;
      }
    });
  }

  String _requireValidName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      throw const CategoryValidationException(
        'Category name cannot be empty.',
      );
    }
    return trimmed;
  }

  Future<Category?> _findById(int id) {
    return (_db.select(_db.categories)..where((c) => c.id.equals(id)))
        .getSingleOrNull();
  }

  Future<Category?> _findActiveNameConflict(
    String trimmedName, {
    int? excludeId,
  }) {
    final lowerTarget = trimmedName.toLowerCase();
    final query = _db.select(_db.categories)
      ..where((c) {
        final base = c.archivedDate.isNull() & c.name.lower().equals(lowerTarget);
        if (excludeId != null) {
          return base & c.id.isNotValue(excludeId);
        }
        return base;
      })
      ..limit(1);
    return query.getSingleOrNull();
  }

  bool _isUniqueNameViolation(Object error) {
    final msg = error.toString();
    return msg.contains('UNIQUE constraint failed') ||
        msg.contains('idx_active_category_name_ci');
  }
}

/// Root Drift database provider for the FinTrack application.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Provider for [CategoryRepository].
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(appDatabaseProvider));
});

/// Reactive stream of active categories with valuation entry counts.
final activeCategoriesProvider =
    StreamProvider<List<CategoryWithEntryCount>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchActiveCategories();
});

/// Reactive stream of archived categories with valuation entry counts.
final archivedCategoriesProvider =
    StreamProvider<List<CategoryWithEntryCount>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchArchivedCategories();
});

/// Reactive stream of all categories (active and archived).
final allCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAllCategories();
});
