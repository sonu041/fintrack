import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/core/theme/app_theme.dart';
import 'package:fintrack/core/utils/date_utils.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/data/repositories/valuation_repository.dart';
import 'package:fintrack/features/categories/category_detail_screen.dart';
import 'package:fintrack/features/dashboard/dashboard_providers.dart';
import 'package:fintrack/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _teardownDb(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
  await tester.runAsync(db.close);
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets(
    'opens Category Detail from Dashboard card, shows same-day HH:mm timestamps, edits via Update Valuation, and updates Dashboard totals',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);
      late int stockId;
      late int sameDayFirstId;
      late int olderEntryId;

      final t1 = DateTime(2026, 12, 2, 9, 15).toUtc().millisecondsSinceEpoch;
      final t2 = DateTime(2026, 12, 2, 16, 40).toUtc().millisecondsSinceEpoch;

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        stockId = cats.firstWhere((c) => c.name == 'Stock').id;

        final older = await valuationRepo.addEntry(
          stockId,
          100000.0,
          '2026-07-10',
          todayDate: '2026-12-02',
          createdAt: DateTime(2026, 7, 10, 11, 0).toUtc().millisecondsSinceEpoch,
        );
        olderEntryId = older.id;

        final firstSameDay = await valuationRepo.addEntry(
          stockId,
          150000.0,
          '2026-12-02',
          todayDate: '2026-12-02',
          createdAt: t1,
        );
        sameDayFirstId = firstSameDay.id;

        await valuationRepo.addEntry(
          stockId,
          160000.0,
          '2026-12-02',
          todayDate: '2026-12-02',
          createdAt: t2,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            todayDateProvider.overrideWithValue('2026-12-02'),
          ],
          child: const FinTrackApp(themeMode: ThemeMode.light),
        ),
      );
      await tester.pumpAndSettle();

      // Dashboard shows latest Stock valuation ₹1,60,000.
      expect(find.text('₹1,60,000'), findsWidgets);

      // Tap Stock card body -> opens Category Detail.
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();

      expect(find.text('Valuation History'), findsOneWidget);
      expect(find.text('3 entries'), findsOneWidget);
      expect(find.byKey(const Key('category-trend-chart')), findsOneWidget);

      // Verify >= 48dp tap target on AppBar + button.
      final addBtnSize = tester.getSize(
        find.byKey(const Key('category-detail-add-button')),
      );
      expect(addBtnSize.width, greaterThanOrEqualTo(48));
      expect(addBtnSize.height, greaterThanOrEqualTo(48));

      // Default 3M range has only 1 distinct date (2026-12-02), so switch to All -> plots 2+ dates!
      expect(find.text('Log 2+ dates to plot your trend'), findsOneWidget);
      await tester.tap(find.byKey(const Key('trend-range-pill-All')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trend-line-chart')), findsOneWidget);

      // Same-day entries display HH:mm local creation time; single-date row does not.
      expect(find.text(formatTimeOfDayFromEpoch(t1)), findsOneWidget);
      expect(find.text(formatTimeOfDayFromEpoch(t2)), findsOneWidget);

      // Edit the older entry (₹1,00,000 on 10 Jul 2026) -> prefilled & CTA says Update Valuation.
      await tester.scrollUntilVisible(
        find.byKey(Key('audit-row-$olderEntryId')),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('audit-edit-$olderEntryId')));
      await tester.pumpAndSettle();

      expect(find.text('Update Valuation'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('check-in-date-chip')),
          matching: find.text('10 Jul 2026'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '100000',
      );
      expect(find.text('First valuation · ₹1,00,000'), findsOneWidget);

      // Change amount to 125000 and update.
      await tester.ensureVisible(find.byKey(const Key('keypad-clear')));
      await tester.tap(find.byKey(const Key('keypad-clear')));
      await tester.pump();
      for (final d in ['1', '2', '5', '0', '0', '0']) {
        await tester.tap(find.byKey(Key('keypad-$d')));
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('check-in-save-button')));
      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      expect(find.text('₹1,25,000'), findsOneWidget);

      // Now edit the later same-day entry or the earlier same-day entry and verify excludeEntryId delta!
      await tester.tap(find.byKey(Key('audit-edit-$sameDayFirstId')));
      await tester.pumpAndSettle();
      expect(find.text('Last: ₹1,25,000 · 10 Jul'), findsOneWidget);
      await tester.tap(find.byKey(const Key('check-in-close-button')));
      await tester.pumpAndSettle();

      // Navigate back to Dashboard and verify Stock still reflects ₹1,60,000.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Total Net Worth'), findsOneWidget);
      expect(find.text('₹1,60,000'), findsWidgets);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'supports two-step delete confirmation with accentDanger and restores ₹0 + No entries yet when last entry deleted',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);
      late int entryId;

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        final ppf = cats.firstWhere((c) => c.name == 'PPF');
        final entry = await valuationRepo.addEntry(
          ppf.id,
          220000.0,
          '2026-11-20',
          todayDate: '2026-12-02',
          createdAt: 1000,
        );
        entryId = entry.id;
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            todayDateProvider.overrideWithValue('2026-12-02'),
          ],
          child: const FinTrackApp(themeMode: ThemeMode.dark),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('₹2,20,000'), findsWidgets);

      await tester.scrollUntilVisible(find.text('PPF'), 200);
      await tester.pumpAndSettle();
      await tester.tap(find.text('PPF'));
      await tester.pumpAndSettle();

      expect(find.text('1 entry'), findsOneWidget);

      // Step 1: tap delete icon -> shows two-step confirmation with Cancel vs Delete.
      await tester.scrollUntilVisible(
        find.byKey(Key('audit-delete-$entryId')),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('audit-delete-$entryId')));
      await tester.pumpAndSettle();

      expect(find.byKey(Key('audit-delete-confirm-$entryId')), findsOneWidget);
      expect(find.byKey(Key('audit-delete-cancel-$entryId')), findsOneWidget);

      final confirmBtn = tester.widget<FilledButton>(
        find.byKey(Key('audit-delete-confirm-btn-$entryId')),
      );
      expect(
        confirmBtn.style?.backgroundColor?.resolve({}),
        FinTrackColors.dark.accentDanger,
      );

      // Cancel preserves entry.
      await tester.tap(find.byKey(Key('audit-delete-cancel-$entryId')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('audit-delete-confirm-$entryId')), findsNothing);
      expect(find.text('1 entry'), findsOneWidget);

      // Confirm deletion removes last entry -> restores ₹0 + No entries yet.
      await tester.tap(find.byKey(Key('audit-delete-$entryId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('audit-delete-confirm-btn-$entryId')));
      await tester.pumpAndSettle();

      expect(find.text('0 entries'), findsOneWidget);
      expect(find.text('No entries yet'), findsWidgets);
      expect(find.text('₹0'), findsOneWidget);

      // Back to Dashboard -> Total Worth recalculated to ₹0 immediately.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('₹0'), findsWidgets);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'gates loading state without bogus ₹0, clears delete confirm on Edit, and renders 2.0x scale delete confirm on 360dp without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      const stock = Category(
        id: 1,
        name: 'Stock',
        liquidity: LiquidityType.liquid,
        archivedDate: null,
        createdAt: 1000,
        updatedAt: 1000,
      );
      const entry = ValuationEntry(
        id: 7,
        categoryId: 1,
        amount: 250000.0,
        entryDate: '2026-11-20',
        createdAt: 1000,
        updatedAt: 1000,
      );

      final entriesController =
          StreamController<List<ValuationEntry>>.broadcast();
      addTearDown(entriesController.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayDateProvider.overrideWithValue('2026-12-02'),
            allCategoriesProvider.overrideWithValue(
              const AsyncValue.data([stock]),
            ),
            categoryEntriesProvider(1).overrideWith(
              (ref) => entriesController.stream,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const CategoryDetailScreen(
              categoryId: 1,
              initialCategory: stock,
            ),
          ),
        ),
      );
      await tester.pump();

      // While loading, spinner shows and no bogus ₹0 or No entries yet renders.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('₹0'), findsNothing);
      expect(find.text('No entries yet'), findsNothing);
      expect(find.text('0 entries'), findsNothing);

      entriesController.add(const [entry]);
      await tester.pumpAndSettle();

      expect(find.text('₹2,50,000'), findsWidgets);

      // Open two-step delete confirmation at 2.0x text scale on 360dp width -> no overflow.
      await tester.scrollUntilVisible(
        find.byKey(const Key('audit-delete-7')),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('audit-delete-7')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('audit-delete-confirm-7')), findsOneWidget);
      expect(find.byKey(const Key('audit-delete-cancel-7')), findsOneWidget);
      expect(find.byKey(const Key('audit-delete-confirm-btn-7')), findsOneWidget);

      // Opening Edit clears the inline delete confirmation before presenting sheet.
      await tester.tap(find.byKey(const Key('audit-edit-7')));
      await tester.pumpAndSettle();
      expect(find.text('Update Valuation'), findsOneWidget);
      await tester.tap(find.byKey(const Key('check-in-close-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audit-delete-confirm-7')), findsNothing);
    },
  );
}
