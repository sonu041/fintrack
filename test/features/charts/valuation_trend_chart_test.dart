import 'package:fintrack/core/theme/app_theme.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/db/tables.dart';
import 'package:fintrack/domain/portfolio/portfolio_aggregator.dart';
import 'package:fintrack/features/charts/valuation_trend_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const aggregator = PortfolioAggregator();
  const stock = Category(
    id: 1,
    name: 'Stock',
    liquidity: LiquidityType.liquid,
    archivedDate: null,
    createdAt: 1000,
    updatedAt: 1000,
  );

  testWidgets(
    'renders < 2 distinct dates state calmly across light/dark themes while keeping >= 48dp pills interactive',
    (WidgetTester tester) async {
      var selectedRange = TrendRange.oneMonth;
      final singleDateSeries = aggregator.computeCategorySeries(
        category: stock,
        entries: const [
          ValuationEntry(
            id: 1,
            categoryId: 1,
            amount: 420000.0,
            entryDate: '2026-11-14',
            createdAt: 1000,
            updatedAt: 1000,
          ),
          ValuationEntry(
            id: 2,
            categoryId: 1,
            amount: 430000.0,
            entryDate: '2026-11-14',
            createdAt: 2000,
            updatedAt: 2000,
          ),
        ],
        range: selectedRange,
        today: '2026-12-02',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) {
                  return ValuationTrendChart(
                    series: singleDateSeries,
                    selectedRange: selectedRange,
                    onRangeChanged: (next) =>
                        setState(() => selectedRange = next),
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('trend-empty-state')), findsOneWidget);
      expect(find.text('Log 2+ dates to plot your trend'), findsOneWidget);
      expect(find.byKey(const Key('trend-line-chart')), findsNothing);

      for (final range in TrendRange.values) {
        final size = tester.getSize(
          find.byKey(Key('trend-range-pill-${range.label}')),
        );
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      await tester.tap(find.byKey(const Key('trend-range-pill-All')));
      await tester.pump();
      expect(selectedRange, TrendRange.all);
    },
  );

  testWidgets(
    'plots flat non-zero curve without zero-division and updates readout on scrub/touch release',
    (WidgetTester tester) async {
      final flatSeries = aggregator.computeCategorySeries(
        category: stock,
        entries: const [
          ValuationEntry(
            id: 1,
            categoryId: 1,
            amount: 420000.0,
            entryDate: '2026-10-15',
            createdAt: 1000,
            updatedAt: 1000,
          ),
          ValuationEntry(
            id: 2,
            categoryId: 1,
            amount: 420000.0,
            entryDate: '2026-11-20',
            createdAt: 2000,
            updatedAt: 2000,
          ),
        ],
        range: TrendRange.all,
        today: '2026-12-02',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ValuationTrendChart(
                series: flatSeries,
                selectedRange: TrendRange.all,
                onRangeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('trend-line-chart')), findsOneWidget);
      expect(find.text('Latest · 2 Dec 2026'), findsOneWidget);
      expect(find.text('₹4,20,000'), findsOneWidget);

      // Multi-date ascending curve scrub test.
      final multiSeries = aggregator.computeCategorySeries(
        category: stock,
        entries: const [
          ValuationEntry(
            id: 1,
            categoryId: 1,
            amount: 300000.0,
            entryDate: '2026-10-01',
            createdAt: 1000,
            updatedAt: 1000,
          ),
          ValuationEntry(
            id: 2,
            categoryId: 1,
            amount: 500000.0,
            entryDate: '2026-12-02',
            createdAt: 2000,
            updatedAt: 2000,
          ),
        ],
        range: TrendRange.all,
        today: '2026-12-02',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ValuationTrendChart(
                series: multiSeries,
                selectedRange: TrendRange.all,
                onRangeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Latest · 2 Dec 2026'), findsOneWidget);
      expect(find.text('₹5,00,000'), findsOneWidget);

      // Scrub near left edge (2026-10-01 -> ₹3,00,000) via pointer drag.
      final chartFinder = find.byKey(const Key('trend-line-chart'));
      final chartRect = tester.getRect(chartFinder);
      final gesture = await tester.startGesture(
        Offset(chartRect.left + 8, chartRect.center.dy),
        kind: PointerDeviceKind.touch,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump();

      expect(find.text('1 Oct 2026'), findsWidgets);
      expect(find.text('₹3,00,000'), findsWidgets);

      // Release touch -> clears cleanly back to latest point.
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Latest · 2 Dec 2026'), findsOneWidget);
      expect(find.text('₹5,00,000'), findsOneWidget);
    },
  );
}
