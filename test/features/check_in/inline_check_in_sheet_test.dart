import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/core/theme/app_theme.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/data/repositories/valuation_repository.dart';
import 'package:fintrack/features/check_in/inline_check_in_sheet.dart';
import 'package:fintrack/features/dashboard/dashboard_providers.dart';
import 'package:fintrack/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _teardownDb(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
  await tester.runAsync(db.close);
}

Key _keypadKeyFor(String k) {
  return switch (k) {
    'Backspace' => const Key('keypad-backspace'),
    'Clear' => const Key('keypad-clear'),
    '+' => const Key('keypad-plus'),
    '-' => const Key('keypad-minus'),
    '*' => const Key('keypad-multiply'),
    '/' => const Key('keypad-divide'),
    '.' => const Key('keypad-dot'),
    '=' => const Key('keypad-equals'),
    _ => Key('keypad-$k'),
  };
}

Future<void> _tapKeypadSequence(WidgetTester tester, List<String> keys) async {
  for (final k in keys) {
    final finder = find.byKey(_keypadKeyFor(k));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets(
    'evaluates arithmetic with 2dp rounding, live delta, >=48dp targets, haptic save, and preserves prior DB rows',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final hapticCalls = <dynamic>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          hapticCalls.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);
      late int fdId;

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        fdId = cats.firstWhere((c) => c.name == 'Fixed Deposit').id;
        await valuationRepo.addEntry(
          fdId,
          420000.0,
          '2026-11-14',
          todayDate: '2026-12-02',
          createdAt: 1000,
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

      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Fixed Deposit'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Fixed Deposit'));
      await tester.pumpAndSettle();

      expect(find.text('Last: ₹4,20,000 · 14 Nov'), findsOneWidget);
      expect(find.text('Today, 2 Dec'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '420000',
      );

      // Verify >= 48x48dp tap targets for close, date chip, keypad keys, and CTA.
      for (final finder in [
        find.byKey(const Key('check-in-close-button')),
        find.byKey(const Key('check-in-date-chip')),
        find.byKey(const Key('keypad-clear')),
        find.byKey(const Key('keypad-backspace')),
        find.byKey(const Key('keypad-divide')),
        find.byKey(const Key('keypad-multiply')),
        find.byKey(const Key('keypad-minus')),
        find.byKey(const Key('keypad-plus')),
        find.byKey(const Key('keypad-dot')),
        find.byKey(const Key('keypad-equals')),
        find.byKey(const Key('keypad-0')),
        find.byKey(const Key('keypad-7')),
        find.byKey(const Key('check-in-save-button')),
      ]) {
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      // Enter `+ 25000.335` onto prefilled `420000`.
      await _tapKeypadSequence(
        tester,
        ['+', '2', '5', '0', '0', '0', '.', '3', '3', '5'],
      );

      expect(find.text('420000 + 25000.335'), findsOneWidget);
      expect(find.text('= ₹4,45,000.34'), findsOneWidget);
      expect(find.text('+₹25,000.34 (+5.95%) since 14 Nov'), findsOneWidget);

      // Verify tabularFigures on expression & evaluated readout.
      final evalText = tester.widget<Text>(
        find.byKey(const Key('check-in-evaluated-text')),
      );
      expect(
        evalText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Tapping `=` simplifies the expression cleanly in place.
      await _tapKeypadSequence(tester, ['=']);
      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '445000.34',
      );

      // Save valuation -> haptic feedback + dismiss + Dashboard animated update.
      await tester.ensureVisible(find.byKey(const Key('check-in-save-button')));
      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(hapticCalls, contains('HapticFeedbackType.lightImpact'));
      expect(find.byKey(const Key('check-in-save-button')), findsNothing);
      expect(find.text('₹4,45,000.34'), findsWidgets);
      expect(find.text('Updated today'), findsOneWidget);

      // Older row remains untouched in SQLite alongside the new entry.
      final persisted = await tester.runAsync(
        () => valuationRepo.watchEntriesForCategory(fdId).first,
      );
      expect(persisted?.length, 2);
      expect(persisted?.map((e) => e.amount), [445000.34, 420000.0]);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'enforces inline validation guardrails, permits ₹0, and omits % when prior is null or ₹0',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);
      late int fdId;
      late int stockId;

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        fdId = cats.firstWhere((c) => c.name == 'Fixed Deposit').id;
        stockId = cats.firstWhere((c) => c.name == 'Stock').id;
        await valuationRepo.addEntry(
          fdId,
          0.0,
          '2026-11-14',
          todayDate: '2026-12-02',
          createdAt: 1000,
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

      // Open sheet on Stock (no prior entries).
      await tester.tap(find.byTooltip('Quick check-in for Stock'));
      await tester.pumpAndSettle();

      FilledButton saveButton() => tester.widget<FilledButton>(
            find.byKey(const Key('check-in-save-button')),
          );

      // Empty input disables Save.
      expect(find.text('Enter an amount'), findsOneWidget);
      expect(saveButton().onPressed, isNull);

      // Incomplete expression disables Save.
      await _tapKeypadSequence(tester, ['4', '2', '0', '0', '0', '0', '+']);
      expect(find.text('Finish expression'), findsOneWidget);
      expect(saveButton().onPressed, isNull);

      // Backspace removes `+`, then `/ 0` triggers division-by-zero hint.
      await _tapKeypadSequence(tester, ['Backspace', '/', '0']);
      expect(find.text('Cannot divide by zero'), findsOneWidget);
      expect(saveButton().onPressed, isNull);

      // Clear and enter `-500` -> negative hint.
      await _tapKeypadSequence(tester, ['Clear', '-', '5', '0', '0']);
      expect(find.text('Amount cannot be negative'), findsOneWidget);
      expect(saveButton().onPressed, isNull);

      // Clear and enter `0` -> Save enabled with First valuation preview.
      await _tapKeypadSequence(tester, ['Clear', '0']);
      expect(find.text('= ₹0'), findsOneWidget);
      expect(find.text('First valuation · ₹0'), findsOneWidget);
      expect(saveButton().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      final stockEntries = await tester.runAsync(
        () => valuationRepo.watchEntriesForCategory(stockId).first,
      );
      expect(stockEntries?.single.amount, 0.0);

      // Open sheet on Fixed Deposit (₹0 prior on 14 Nov) -> omits % cleanly.
      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Fixed Deposit'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Fixed Deposit'));
      await tester.pumpAndSettle();
      await _tapKeypadSequence(tester, ['Clear', '2', '5', '0', '0', '0']);
      final statusPill = tester.widget<Text>(
        find.byKey(const Key('check-in-status-pill')),
      );
      expect(statusPill.data, '+₹25,000 since 14 Nov');
      expect(statusPill.data, isNot(contains('%')));

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'supports backdating with blocked future dates, Today reset, and same-day multiple entries',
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

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        stockId = cats.firstWhere((c) => c.name == 'Stock').id;
        await valuationRepo.addEntry(
          stockId,
          100000.0,
          '2026-07-10',
          todayDate: '2026-12-02',
          createdAt: 1000,
        );
        await valuationRepo.addEntry(
          stockId,
          200000.0,
          '2026-11-14',
          todayDate: '2026-12-02',
          createdAt: 2000,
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

      await tester.tap(find.byTooltip('Quick check-in for Stock'));
      await tester.pumpAndSettle();

      // Open date picker and verify future dates after 2026-12-02 are blocked.
      await tester.tap(find.byKey(const Key('check-in-date-chip')));
      await tester.pumpAndSettle();

      final datePicker =
          tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
      expect(datePicker.lastDate, DateTime(2026, 12, 2));

      // Navigate back 4 months (Dec -> Nov -> Oct -> Sep -> Aug 2026) and pick 15 Aug.
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byTooltip('Previous month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('15 Aug 2026'), findsOneWidget);
      expect(find.byKey(const Key('check-in-today-reset')), findsOneWidget);
      // Prior entry context updates to 10 Jul (ignoring Nov 14 entry).
      expect(find.text('Last: ₹1,00,000 · 10 Jul'), findsOneWidget);

      // Test Today reset button, then pick 15 Aug again and save.
      await tester.tap(find.byKey(const Key('check-in-today-reset')));
      await tester.pumpAndSettle();
      expect(find.text('Today, 2 Dec'), findsOneWidget);
      expect(find.byKey(const Key('check-in-today-reset')), findsNothing);

      await tester.tap(find.byKey(const Key('check-in-date-chip')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byTooltip('Previous month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await _tapKeypadSequence(tester, ['Clear', '1', '5', '0', '0', '0', '0']);
      expect(find.text('+₹50,000 (+50.00%) since 10 Jul'), findsOneWidget);

      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      // Dashboard keeps Nov 14's ₹2,00,000 as effective on Dec 2 while DB has 3 rows.
      expect(find.text('₹2,00,000'), findsWidgets);

      // Record two same-day entries on 2026-12-02 and verify both are preserved.
      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Stock'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Stock'));
      await tester.pumpAndSettle();
      await _tapKeypadSequence(tester, ['Clear', '2', '1', '0', '0', '0', '0']);
      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Stock'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Stock'));
      await tester.pumpAndSettle();
      await _tapKeypadSequence(tester, ['+', '1', '0', '0', '0', '0']);
      await tester.tap(find.byKey(const Key('check-in-save-button')));
      await tester.pumpAndSettle();

      expect(find.text('₹2,20,000'), findsWidgets);
      final entries = await tester.runAsync(
        () => valuationRepo.watchEntriesForCategory(stockId).first,
      );
      expect(entries?.length, 5);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'completes full dark-mode Reduce-Motion check-in flow under 5 seconds (INST-1)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        final fd = cats.firstWhere((c) => c.name == 'Fixed Deposit');
        await valuationRepo.addEntry(
          fd.id,
          420000.0,
          '2026-11-14',
          todayDate: '2026-12-02',
          createdAt: 1000,
        );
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

      final stopwatch = Stopwatch()..start();

      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Fixed Deposit'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Fixed Deposit'));
      await tester.pumpAndSettle();

      await _tapKeypadSequence(tester, ['+', '2', '5', '0', '0', '0']);
      expect(find.text('= ₹4,45,000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('check-in-save-button')));
      // Under Reduce Motion, a single settle snaps immediately (`Duration.zero`).
      await tester.pumpAndSettle();

      stopwatch.stop();

      expect(tester.takeException(), isNull);
      expect(find.text('₹4,45,000'), findsWidgets);
      expect(stopwatch.elapsedMilliseconds, lessThan(5000));

      // Verify TweenAnimationBuilder on Dashboard uses Duration.zero under Reduce Motion.
      final builders = tester.widgetList<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(builders, isNotEmpty);
      for (final builder in builders) {
        expect(builder.duration, Duration.zero);
      }

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'renders cleanly at 2.0x text scale with zero overflow and expandable >=48dp keypad buttons',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final valuationRepo = ValuationRepository(db);

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        final fd = cats.firstWhere((c) => c.name == 'Fixed Deposit');
        await valuationRepo.addEntry(
          fd.id,
          420000.0,
          '2026-11-14',
          todayDate: '2026-12-02',
          createdAt: 1000,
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

      await tester.scrollUntilVisible(
        find.byTooltip('Quick check-in for Fixed Deposit'),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick check-in for Fixed Deposit'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final key in [
        const Key('keypad-clear'),
        const Key('keypad-backspace'),
        const Key('keypad-7'),
        const Key('keypad-plus'),
        const Key('keypad-equals'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'prefills from late-arriving entries stream only when user has not edited expression',
    (WidgetTester tester) async {
      const category = Category(
        id: 1,
        name: 'Fixed Deposit',
        liquidity: LiquidityType.liquid,
        iconKey: 'account_balance',
        colorHex: '#0F766E',
        archivedDate: null,
        createdAt: 1000,
        updatedAt: 1000,
      );

      final controller1 = StreamController<List<ValuationEntry>>.broadcast();
      addTearDown(controller1.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayDateProvider.overrideWithValue('2026-12-02'),
            allValuationEntriesProvider.overrideWith((ref) => controller1.stream),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: InlineCheckInSheet(
                key: Key('late-prefill-1'),
                category: category,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '0',
      );

      // Stream emits while user has not edited -> prefills latest entry.
      controller1.add(const [
        ValuationEntry(
          id: 1,
          categoryId: 1,
          amount: 420000.5,
          entryDate: '2026-11-14',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '420000.5',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets(
    'does not overwrite user-edited expression when late entries stream arrives',
    (WidgetTester tester) async {
      const category = Category(
        id: 1,
        name: 'Fixed Deposit',
        liquidity: LiquidityType.liquid,
        iconKey: 'account_balance',
        colorHex: '#0F766E',
        archivedDate: null,
        createdAt: 1000,
        updatedAt: 1000,
      );

      final controller2 = StreamController<List<ValuationEntry>>.broadcast();
      addTearDown(controller2.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayDateProvider.overrideWithValue('2026-12-02'),
            allValuationEntriesProvider.overrideWith((ref) => controller2.stream),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: InlineCheckInSheet(
                key: Key('late-prefill-2'),
                category: category,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await _tapKeypadSequence(tester, ['5', '0', '0']);
      controller2.add(const [
        ValuationEntry(
          id: 1,
          categoryId: 1,
          amount: 420000.0,
          entryDate: '2026-11-14',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const Key('check-in-expression-text'))).data,
        '500',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
