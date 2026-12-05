import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/core/theme/app_theme.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/domain/portfolio/portfolio_aggregator.dart';
import 'package:fintrack/features/dashboard/dashboard_providers.dart';
import 'package:fintrack/features/dashboard/dashboard_screen.dart';
import 'package:fintrack/features/dashboard/widgets/category_card.dart';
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
    'fresh seeded launch displays ₹0 totals, empty split track, No entries yet, and check-in hint with zero bottom bar',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());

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

      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Total Net Worth'), findsOneWidget);
      expect(find.text('As of 2 Dec 2026'), findsOneWidget);
      expect(find.text('₹0'), findsWidgets);
      expect(find.text('Liquid ₹0'), findsOneWidget);
      expect(find.text('Locked ₹0'), findsOneWidget);
      expect(find.byKey(const Key('liquidity-split-bar-empty')), findsOneWidget);
      expect(find.byKey(const Key('hero-trend-chart-slot')), findsOneWidget);
      expect(find.text('Asset Categories'), findsOneWidget);
      expect(find.text('4 active'), findsOneWidget);
      expect(
        find.text('Tap + on any category to record your first check-in'),
        findsOneWidget,
      );

      // Verify >= 48x48dp hit targets on Manage and + quick check-in buttons.
      final manageSize =
          tester.getSize(find.widgetWithText(TextButton, 'Manage'));
      expect(manageSize.height, greaterThanOrEqualTo(48));

      final plusButton = find.byTooltip('Quick check-in for Fixed Deposit');
      final plusSize = tester.getSize(plusButton);
      expect(plusSize.width, greaterThanOrEqualTo(48));
      expect(plusSize.height, greaterThanOrEqualTo(48));

      expect(find.text('Fixed Deposit'), findsOneWidget);
      expect(find.text('Stock'), findsOneWidget);
      expect(find.text('No entries yet'), findsWidgets);

      await tester.scrollUntilVisible(find.text('PPF'), 200);
      await tester.pumpAndSettle();

      expect(find.text('Mutual Fund'), findsOneWidget);
      expect(find.text('PPF'), findsOneWidget);
      expect(find.text('No entries yet'), findsWidgets);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'displays staggered carry-forward valuations, same-day tie-break, archive exclusion, and Liquid/Locked split',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final categoryRepo = CategoryRepository(db);

      await tester.runAsync(() async {
        final categories = await db.select(db.categories).get();
        final fd = categories.firstWhere((c) => c.name == 'Fixed Deposit');
        final stock = categories.firstWhere((c) => c.name == 'Stock');
        final mf = categories.firstWhere((c) => c.name == 'Mutual Fund');
        final ppf = categories.firstWhere((c) => c.name == 'PPF');

        // Archive Fixed Deposit on 2026-11-15 with an older entry (excluded on 2026-12-02).
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: fd.id,
                amount: 300000.0,
                entryDate: '2026-10-01',
                createdAt: 1000,
                updatedAt: 1000,
              ),
            );
        await categoryRepo.archiveCategory(fd.id, archiveDate: '2026-11-15');

        // Stock: 2026-11-28 -> ₹5,00,000 (4d ago)
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: stock.id,
                amount: 500000.0,
                entryDate: '2026-11-28',
                createdAt: 1001,
                updatedAt: 1001,
              ),
            );

        // PPF: 2026-11-10 -> ₹2,00,000 (22d ago)
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: ppf.id,
                amount: 200000.0,
                entryDate: '2026-11-10',
                createdAt: 1002,
                updatedAt: 1002,
              ),
            );

        // Mutual Fund: two same-day entries on 2026-12-02; latest createdAt wins.
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: mf.id,
                amount: 50000.0,
                entryDate: '2026-12-02',
                createdAt: 1003,
                updatedAt: 1003,
              ),
            );
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: mf.id,
                amount: 100000.0,
                entryDate: '2026-12-02',
                createdAt: 2000,
                updatedAt: 2000,
              ),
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

      // Total = 5,00,000 + 1,00,000 + 2,00,000 = ₹8,00,000
      // Liquid = ₹6,00,000 (75.0%), Locked = ₹2,00,000 (25.0%)
      expect(find.text('₹8,00,000'), findsWidgets);
      expect(
        tester.widget<Text>(find.byKey(const Key('trend-chart-readout-value'))).data,
        '₹8,00,000',
      );
      expect(find.text('Liquid ₹6,00,000 (75.0%)'), findsOneWidget);
      expect(find.text('Locked ₹2,00,000 (25.0%)'), findsOneWidget);
      expect(find.byKey(const Key('liquidity-split-bar')), findsOneWidget);
      expect(find.text('3 active'), findsOneWidget);
      expect(find.text('Fixed Deposit'), findsNothing);
      expect(
        find.text('Tap + on any category to record your first check-in'),
        findsNothing,
      );

      await tester.scrollUntilVisible(find.text('Stock'), 200);
      await tester.pumpAndSettle();
      expect(find.text('₹5,00,000'), findsOneWidget);
      expect(find.text('Updated 4d ago'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Mutual Fund'), 200);
      await tester.pumpAndSettle();
      expect(find.text('₹1,00,000'), findsOneWidget);
      expect(find.text('Updated today'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('PPF'), 200);
      await tester.pumpAndSettle();

      expect(find.text('₹2,00,000'), findsOneWidget);
      expect(find.text('Updated 22d ago'), findsOneWidget);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'all categories archived renders ₹0 Hero and All categories archived card linking to Category Manager',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final categoryRepo = CategoryRepository(db);

      await tester.runAsync(() async {
        final categories = await categoryRepo.watchAllCategories().first;
        for (final cat in categories) {
          await categoryRepo.archiveCategory(cat.id, archiveDate: '2026-12-01');
        }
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

      expect(find.text('₹0'), findsOneWidget);
      expect(find.text('0 active'), findsOneWidget);
      expect(find.text('All categories archived'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Open Category Manager'),
        150,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Open Category Manager'));
      await tester.pumpAndSettle();

      expect(find.text('Category Manager'), findsOneWidget);

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'dark mode with 1.6x text scaling and multi-crore INR amounts renders without overflow and preserves tabularFigures',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final categoryRepo = CategoryRepository(db);

      await tester.runAsync(() async {
        final categories = await categoryRepo.watchAllCategories().first;
        final stock = categories.firstWhere((c) => c.name == 'Stock');

        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: stock.id,
                amount: 12540000.50,
                entryDate: '2026-11-30',
                createdAt: 1000,
                updatedAt: 1000,
              ),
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

      expect(tester.takeException(), isNull);
      expect(find.text('₹1,25,40,000.50'), findsWidgets);
      expect(find.text('Liquid ₹1,25,40,000.50 (100.0%)'), findsOneWidget);

      final heroWorthText =
          tester.widget<Text>(find.text('₹1,25,40,000.50').first);
      expect(
        heroWorthText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      final context = tester.element(find.byType(Scaffold));
      expect(
        Theme.of(context).scaffoldBackgroundColor,
        FinTrackColors.dark.surfaceBase,
      );

      await tester.scrollUntilVisible(find.text('Updated 2d ago'), 200);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final stalenessText = tester.widget<Text>(find.text('Updated 2d ago'));
      expect(
        stalenessText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      await _teardownDb(tester, db);
    },
  );

  testWidgets(
    'CategoryCard isolates + tap target from card body tap seam',
    (WidgetTester tester) async {
      var cardTapped = 0;
      var plusTapped = 0;

      const item = CategoryDashboardItem(
        category: Category(
          id: 1,
          name: 'Stock',
          liquidity: LiquidityType.liquid,
          iconKey: 'trending_up',
          colorHex: '#1D4ED8',
          archivedDate: null,
          createdAt: 1000,
          updatedAt: 1000,
        ),
        effectiveAmount: 500000.0,
        latestEntry: null,
        stalenessLabel: 'Updated 4d ago',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CategoryCard(
                item: item,
                onTap: () => cardTapped++,
                onQuickCheckIn: () => plusTapped++,
              ),
            ),
          ),
        ),
      );

      final plusFinder = find.byTooltip('Quick check-in for Stock');
      final plusSize = tester.getSize(plusFinder);
      expect(plusSize.width, greaterThanOrEqualTo(48));
      expect(plusSize.height, greaterThanOrEqualTo(48));

      await tester.tap(plusFinder);
      await tester.pump();
      expect(plusTapped, 1);
      expect(cardTapped, 0);

      await tester.tap(find.text('Stock'));
      await tester.pump();
      expect(plusTapped, 1);
      expect(cardTapped, 1);
    },
  );

  testWidgets(
    '390dp phone at 1.0x text scale wraps long category name and multi-crore amount cleanly without squeezing or overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const item = CategoryDashboardItem(
        category: Category(
          id: 1,
          name: 'Sovereign Gold Bond',
          liquidity: LiquidityType.locked,
          iconKey: 'diamond',
          colorHex: '#B45309',
          archivedDate: null,
          createdAt: 1000,
          updatedAt: 1000,
        ),
        effectiveAmount: 12540000.50,
        latestEntry: null,
        stalenessLabel: 'Updated 12d ago',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CategoryCard(item: item),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Sovereign Gold Bond'), findsOneWidget);
      expect(find.text('₹1,25,40,000.50'), findsOneWidget);
      // Wrap places the multi-crore amount on its own run below the category
      // name instead of squeezing the name into a narrow column.
      expect(
        tester.getTopLeft(find.text('₹1,25,40,000.50')).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.text('Sovereign Gold Bond')).dy,
        ),
      );
      expect(
        tester.getSize(find.text('Sovereign Gold Bond')).width,
        greaterThan(150),
      );
    },
  );

  testWidgets(
    'empty zero-category snapshot displays No categories yet instead of All categories archived',
    (WidgetTester tester) async {
      final emptySnapshot = DashboardSnapshot(
        asOfDate: '2026-12-02',
        totalWorth: 0.0,
        liquidTotal: 0.0,
        lockedTotal: 0.0,
        categories: const [],
        totalCategoryCount: 0,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardSnapshotProvider.overrideWithValue(
              AsyncValue.data(emptySnapshot),
            ),
            portfolioTrendSeriesProvider.overrideWithValue(
              AsyncValue.data(
                TrendSeries(
                  range: TrendRange.threeMonths,
                  windowStart: '2026-09-02',
                  windowEnd: '2026-12-02',
                  points: const [],
                  distinctEntryDateCount: 0,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No categories yet'), findsOneWidget);
      expect(find.text('All categories archived'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Open Category Manager'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'HeroWorthCard renders live portfolio trend chart with interactive 1M–All range switching',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());

      await tester.runAsync(() async {
        final cats = await db.select(db.categories).get();
        final stock = cats.firstWhere((c) => c.name == 'Stock');
        final ppf = cats.firstWhere((c) => c.name == 'PPF');

        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: stock.id,
                amount: 300000.0,
                entryDate: '2026-06-15',
                createdAt: 1000,
                updatedAt: 1000,
              ),
            );
        await db.into(db.valuationEntries).insert(
              ValuationEntriesCompanion.insert(
                categoryId: ppf.id,
                amount: 200000.0,
                entryDate: '2026-11-28',
                createdAt: 2000,
                updatedAt: 2000,
              ),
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

      // Default 3M window contains only 2026-11-28 -> calm empty trend message.
      expect(find.byKey(const Key('hero-trend-chart-slot')), findsOneWidget);
      expect(find.text('Log 2+ dates to plot your trend'), findsOneWidget);

      // Switching to 6M / All includes 2026-06-15 -> plots the live chart.
      await tester.tap(find.byKey(const Key('trend-range-pill-6M')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trend-line-chart')), findsOneWidget);
      expect(find.text('Latest · 2 Dec 2026'), findsOneWidget);

      await tester.tap(find.byKey(const Key('trend-range-pill-All')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trend-line-chart')), findsOneWidget);

      await _teardownDb(tester, db);
    },
  );
}
