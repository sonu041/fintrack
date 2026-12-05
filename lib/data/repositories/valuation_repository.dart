import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../db/app_database.dart';
import 'category_repository.dart';

/// Thrown when a valuation mutation fails domain validation (`AD-2`, `AD-4`, `C5`).
class ValuationValidationException implements Exception {
  const ValuationValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when updating or deleting a valuation entry that no longer exists.
class ValuationNotFoundException implements Exception {
  const ValuationNotFoundException(this.entryId);

  final int entryId;

  @override
  String toString() => 'Valuation entry #$entryId was not found.';
}

/// Repository exposing reactive Drift streams and validated writes for
/// `valuation_entries` (`AD-1`, `AD-2`, `AD-3`, `AD-4`).
class ValuationRepository {
  ValuationRepository(this._db);

  final AppDatabase _db;

  double _validateAndNormalize({
    required double amount,
    required String entryDate,
    String? todayDate,
  }) {
    if (!amount.isFinite) {
      throw const ValuationValidationException(
        'Amount must be a finite number.',
      );
    }

    final roundedAmount = roundToPaise(amount);
    if (roundedAmount < 0.0) {
      throw const ValuationValidationException(
        'Amount cannot be negative.',
      );
    }

    try {
      parseLocalDate(entryDate);
    } on FormatException {
      throw ValuationValidationException(
        'Invalid entry date (expected YYYY-MM-DD): $entryDate',
      );
    }

    final effectiveToday = todayDate ?? todayLocalDate();
    try {
      parseLocalDate(effectiveToday);
    } on FormatException {
      throw ValuationValidationException(
        'Invalid reference date (expected YYYY-MM-DD): $effectiveToday',
      );
    }

    if (entryDate.compareTo(effectiveToday) > 0) {
      throw const ValuationValidationException(
        'Entry date cannot be in the future.',
      );
    }

    return roundedAmount;
  }

  /// Reactive stream of all valuation entries ordered chronologically by
  /// `(entry_date, created_at, id)`.
  Stream<List<ValuationEntry>> watchAllEntries() {
    return (_db.select(_db.valuationEntries)
          ..orderBy([
            (e) => OrderingTerm.asc(e.entryDate),
            (e) => OrderingTerm.asc(e.createdAt),
            (e) => OrderingTerm.asc(e.id),
          ]))
        .watch();
  }

  /// Reactive stream of valuation entries for [categoryId], ordered
  /// reverse-chronologically by `(entry_date DESC, created_at DESC, id DESC)`.
  Stream<List<ValuationEntry>> watchEntriesForCategory(int categoryId) {
    return (_db.select(_db.valuationEntries)
          ..where((e) => e.categoryId.equals(categoryId))
          ..orderBy([
            (e) => OrderingTerm.desc(e.entryDate),
            (e) => OrderingTerm.desc(e.createdAt),
            (e) => OrderingTerm.desc(e.id),
          ]))
        .watch();
  }

  /// Persists a new timestamped valuation entry non-destructively (`INV-2`, `FR-6`).
  ///
  /// Validates that [amount] is finite and `>= 0.0`, rounds via [roundToPaise],
  /// validates [entryDate] as `YYYY-MM-DD`, blocks dates after [todayDate], and
  /// preserves all existing same-day and historical entries.
  Future<ValuationEntry> addEntry(
    int categoryId,
    double amount,
    String entryDate, {
    String? todayDate,
    int? createdAt,
  }) async {
    final roundedAmount = _validateAndNormalize(
      amount: amount,
      entryDate: entryDate,
      todayDate: todayDate,
    );

    return _db.transaction(() async {
      final category = await (_db.select(_db.categories)
            ..where((c) => c.id.equals(categoryId)))
          .getSingleOrNull();
      if (category == null) {
        throw ValuationValidationException(
          'Category #$categoryId was not found.',
        );
      }

      final now = createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;
      return _db.into(_db.valuationEntries).insertReturning(
            ValuationEntriesCompanion.insert(
              categoryId: categoryId,
              amount: roundedAmount,
              entryDate: entryDate,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });
  }

  /// Updates an existing valuation entry's [amount] and [entryDate] (`FR-9`,
  /// `AD-2`, `AD-4`), preserving `createdAt` tie-breakers.
  Future<ValuationEntry> updateEntry(
    int id,
    double amount,
    String entryDate, {
    String? todayDate,
  }) async {
    final roundedAmount = _validateAndNormalize(
      amount: amount,
      entryDate: entryDate,
      todayDate: todayDate,
    );

    return _db.transaction(() async {
      final existing = await (_db.select(_db.valuationEntries)
            ..where((e) => e.id.equals(id)))
          .getSingleOrNull();
      if (existing == null) {
        throw ValuationNotFoundException(id);
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final updated = await (_db.update(_db.valuationEntries)
            ..where((e) => e.id.equals(id)))
          .writeReturning(
        ValuationEntriesCompanion(
          amount: Value(roundedAmount),
          entryDate: Value(entryDate),
          updatedAt: Value(now),
        ),
      );
      return updated.single;
    });
  }

  /// Deletes a single valuation entry by [id] (`FR-9`).
  ///
  /// Throws [ValuationNotFoundException] when no row matches [id].
  Future<void> deleteEntry(int id) async {
    await _db.transaction(() async {
      final deleted = await (_db.delete(_db.valuationEntries)
            ..where((e) => e.id.equals(id)))
          .go();
      if (deleted == 0) {
        throw ValuationNotFoundException(id);
      }
    });
  }
}

/// Provider for [ValuationRepository].
final valuationRepositoryProvider = Provider<ValuationRepository>((ref) {
  return ValuationRepository(ref.watch(appDatabaseProvider));
});

/// Reactive stream of all persisted valuation entries.
final allValuationEntriesProvider = StreamProvider<List<ValuationEntry>>((ref) {
  return ref.watch(valuationRepositoryProvider).watchAllEntries();
});
