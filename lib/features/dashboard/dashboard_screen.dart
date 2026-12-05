import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/db/app_database.dart';
import '../categories/category_detail_screen.dart';
import '../categories/category_manager_screen.dart';
import '../charts/valuation_trend_chart.dart';
import '../check_in/inline_check_in_sheet.dart';
import 'dashboard_providers.dart';
import 'widgets/category_card.dart';
import 'widgets/hero_worth_card.dart';

/// Single-hub Home Dashboard displaying carry-forward Total Net Worth,
/// `Liquid`/`Locked` allocation, and active asset category cards.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  void _openManager(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CategoryManagerScreen(),
      ),
    );
  }

  void _openCategoryDetail(BuildContext context, Category category) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryDetailScreen(
          categoryId: category.id,
          initialCategory: category,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FinTrackColors.of(context);
    final snapshotAsync = ref.watch(dashboardSnapshotProvider);
    final selectedRange = ref.watch(dashboardTrendRangeProvider);
    final trendSeriesAsync = ref.watch(portfolioTrendSeriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FinTrack'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => _openManager(context),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Manage'),
            ),
          ),
        ],
      ),
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Unable to load portfolio: $err',
                  style: TextStyle(color: colors.accentDanger),
                ),
              ),
            ),
          ],
        ),
        data: (snapshot) {
          final activeCount = snapshot.categories.length;
          final trendWidget = trendSeriesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Text(
              'Unable to plot trend: $err',
              style: TextStyle(color: colors.accentDanger),
            ),
            data: (series) => ValuationTrendChart(
              series: series,
              selectedRange: selectedRange,
              onRangeChanged: (next) => ref
                  .read(dashboardTrendRangeProvider.notifier)
                  .setRange(next),
            ),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              HeroWorthCard(
                snapshot: snapshot,
                trendChartSlot: trendWidget,
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Asset Categories',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      '$activeCount active',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.inkSecondary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (snapshot.allCategoriesArchived)
                _EmptyCategoriesCard(
                  title: 'All categories archived',
                  subtitle:
                      'Restore a category or create a new one in Category Manager.',
                  onOpenManager: () => _openManager(context),
                )
              else if (snapshot.categories.isEmpty)
                _EmptyCategoriesCard(
                  title: 'No categories yet',
                  subtitle:
                      'Create your first asset category in Category Manager.',
                  onOpenManager: () => _openManager(context),
                )
              else ...[
                if (!snapshot.hasAnyEntries) ...[
                  _SeededCheckInHint(colors: colors),
                  const SizedBox(height: 12),
                ],
                for (final item in snapshot.categories) ...[
                  CategoryCard(
                    item: item,
                    onTap: () => _openCategoryDetail(context, item.category),
                    onQuickCheckIn: () => InlineCheckInSheet.show(
                      context,
                      category: item.category,
                      latestEntry: item.latestEntry,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SeededCheckInHint extends StatelessWidget {
  const _SeededCheckInHint({required this.colors});

  final FinTrackColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Row(
        children: [
          Icon(
            Icons.add_circle_outline_rounded,
            size: 18,
            color: colors.accentPrimary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tap + on any category to record your first check-in',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.inkSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCategoriesCard extends StatelessWidget {
  const _EmptyCategoriesCard({
    required this.title,
    required this.subtitle,
    required this.onOpenManager,
  });

  final String title;
  final String subtitle;
  final VoidCallback onOpenManager;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onOpenManager,
              child: const Text('Open Category Manager'),
            ),
          ],
        ),
      ),
    );
  }
}
