import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/animated_inr_text.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/valuation_repository.dart';
import '../../domain/portfolio/portfolio_aggregator.dart';
import '../charts/valuation_trend_chart.dart';
import '../check_in/inline_check_in_sheet.dart';
import '../dashboard/dashboard_providers.dart';
import 'category_visuals.dart';

/// Category Detail surface displaying a category's current valuation,
/// actual-only trend graph (`1M`–`All`), `+` quick check-in, and
/// reverse-chronological timestamped audit log with edit/delete (`FR-9`, `FR-10`).
class CategoryDetailScreen extends ConsumerStatefulWidget {
  const CategoryDetailScreen({
    super.key,
    required this.categoryId,
    this.initialCategory,
  });

  final int categoryId;
  final Category? initialCategory;

  @override
  ConsumerState<CategoryDetailScreen> createState() =>
      _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends ConsumerState<CategoryDetailScreen> {
  int? _confirmDeleteEntryId;
  bool _isDeleting = false;
  String? _deleteError;

  Future<void> _confirmDelete(ValuationEntry entry) async {
    if (_isDeleting) return;
    setState(() {
      _isDeleting = true;
      _deleteError = null;
    });

    try {
      await ref.read(valuationRepositoryProvider).deleteEntry(entry.id);
      if (!mounted) return;
      setState(() {
        _confirmDeleteEntryId = null;
        _isDeleting = false;
      });
    } on ValuationNotFoundException {
      if (!mounted) return;
      setState(() {
        _confirmDeleteEntryId = null;
        _isDeleting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _deleteError = 'Unable to delete entry: $e';
      });
    }
  }

  Future<void> _openCheckIn({
    required Category category,
    ValuationEntry? latestEntry,
    ValuationEntry? editingEntry,
  }) {
    if (_confirmDeleteEntryId != null || _deleteError != null) {
      setState(() {
        _confirmDeleteEntryId = null;
        _deleteError = null;
      });
    }
    return InlineCheckInSheet.show(
      context,
      category: category,
      latestEntry: latestEntry,
      editingEntry: editingEntry,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final today = ref.watch(todayDateProvider);
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final entriesAsync = ref.watch(categoryEntriesProvider(widget.categoryId));
    final selectedRange =
        ref.watch(categoryDetailTrendRangeProvider(widget.categoryId));
    final trendSeriesAsync =
        ref.watch(categoryTrendSeriesProvider(widget.categoryId));

    Category? category = widget.initialCategory;
    final allCats = categoriesAsync.asData?.value;
    if (allCats != null) {
      for (final c in allCats) {
        if (c.id == widget.categoryId) {
          category = c;
          break;
        }
      }
    }

    if (category == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Category Detail')),
        body: categoriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load category: $err',
                style: TextStyle(color: colors.accentDanger),
              ),
            ),
          ),
          data: (_) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Category not found.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ),
      );
    }

    final resolvedCategory = category;
    final loadedEntries = entriesAsync.asData?.value;
    final latestForAdd = loadedEntries != null
        ? PortfolioAggregator.resolveEffectiveEntry(
            categoryId: resolvedCategory.id,
            entries: loadedEntries,
            asOfDate: today,
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(resolvedCategory.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              key: const Key('category-detail-add-button'),
              tooltip: 'Add check-in for ${resolvedCategory.name}',
              onPressed: loadedEntries == null
                  ? null
                  : () => _openCheckIn(
                        category: resolvedCategory,
                        latestEntry: latestForAdd,
                      ),
              icon: Icon(Icons.add_rounded, color: colors.accentPrimary),
            ),
          ),
        ],
      ),
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Unable to load history: $err',
              style: TextStyle(color: colors.accentDanger),
            ),
          ),
        ),
        data: (entries) {
          final latestEffectiveEntry =
              PortfolioAggregator.resolveEffectiveEntry(
            categoryId: resolvedCategory.id,
            entries: entries,
            asOfDate: today,
          );
          final effectiveAmount = latestEffectiveEntry != null
              ? roundToPaise(latestEffectiveEntry.amount)
              : 0.0;
          final stalenessLabel = formatStalenessBadge(
            latestEffectiveEntry?.entryDate,
            today,
          );

          final dateCounts = <String, int>{};
          for (final entry in entries) {
            dateCounts[entry.entryDate] =
                (dateCounts[entry.entryDate] ?? 0) + 1;
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                  side: BorderSide(color: colors.borderHairline),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CategoryBadge(
                            colorHex: resolvedCategory.colorHex,
                            iconKey: resolvedCategory.iconKey,
                            fallbackColor: colors.accentPrimary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                LiquidityPill(
                                  liquidity: resolvedCategory.liquidity,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    stalenessLabel,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.inkSecondary,
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AnimatedInrText(
                        amount: effectiveAmount,
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              color: colors.inkPrimary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                      ),
                      const SizedBox(height: 16),
                      trendSeriesAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (err, _) => Text(
                          'Unable to plot trend: $err',
                          style: TextStyle(color: colors.accentDanger),
                        ),
                        data: (series) => ValuationTrendChart(
                          key: const Key('category-trend-chart'),
                          series: series,
                          selectedRange: selectedRange,
                          onRangeChanged: (next) => ref
                              .read(
                                categoryDetailTrendRangeProvider(
                                  widget.categoryId,
                                ).notifier,
                              )
                              .setRange(next),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Valuation History',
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
                      entries.length == 1
                          ? '1 entry'
                          : '${entries.length} entries',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.inkSecondary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                    ),
                  ),
                ],
              ),
              if (_deleteError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _deleteError!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.accentDanger,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              if (entries.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No entries yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap + to record the first valuation for ${resolvedCategory.name}.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () =>
                              _openCheckIn(category: resolvedCategory),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add Check-In'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    for (final entry in entries) ...[
                      _AuditLogRowCard(
                        entry: entry,
                        showSameDayTime: (dateCounts[entry.entryDate] ?? 0) > 1,
                        isConfirmingDelete: _confirmDeleteEntryId == entry.id,
                        isDeleting: _isDeleting,
                        onEdit: () => _openCheckIn(
                          category: resolvedCategory,
                          editingEntry: entry,
                        ),
                        onRequestDelete: () => setState(() {
                          _deleteError = null;
                          _confirmDeleteEntryId =
                              _confirmDeleteEntryId == entry.id
                                  ? null
                                  : entry.id;
                        }),
                        onCancelDelete: () =>
                            setState(() => _confirmDeleteEntryId = null),
                        onConfirmDelete: () => _confirmDelete(entry),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AuditLogRowCard extends StatelessWidget {
  const _AuditLogRowCard({
    required this.entry,
    required this.showSameDayTime,
    required this.isConfirmingDelete,
    required this.isDeleting,
    required this.onEdit,
    required this.onRequestDelete,
    required this.onCancelDelete,
    required this.onConfirmDelete,
  });

  final ValuationEntry entry;
  final bool showSameDayTime;
  final bool isConfirmingDelete;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onRequestDelete;
  final VoidCallback onCancelDelete;
  final VoidCallback onConfirmDelete;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateText = formatDisplayDate(entry.entryDate);
    final timeText =
        showSameDayTime ? formatTimeOfDayFromEpoch(entry.createdAt) : null;

    return Card(
      key: Key('audit-row-${entry.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isDeleting ? null : onEdit,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          InrFormatter.format(entry.amount),
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              dateText,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.inkSecondary,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                            if (timeText != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSm,
                                  ),
                                ),
                                child: Text(
                                  timeText,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.inkSecondary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('audit-edit-${entry.id}'),
                    tooltip: 'Edit entry from $dateText',
                    onPressed: isDeleting ? null : onEdit,
                    icon: Icon(
                      Icons.edit_outlined,
                      color: colors.inkSecondary,
                    ),
                  ),
                  IconButton(
                    key: Key('audit-delete-${entry.id}'),
                    tooltip: 'Delete entry from $dateText',
                    onPressed: isDeleting ? null : onRequestDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: isConfirmingDelete
                          ? colors.accentDanger
                          : colors.inkSecondary,
                    ),
                  ),
                ],
              ),
              if (isConfirmingDelete) ...[
                const SizedBox(height: 10),
                Container(
                  key: Key('audit-delete-confirm-${entry.id}'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.accentDanger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(
                      color: colors.accentDanger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Delete ${InrFormatter.format(entry.amount)} entry from $dateText?',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton(
                            key: Key('audit-delete-cancel-${entry.id}'),
                            onPressed: isDeleting ? null : onCancelDelete,
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            key: Key('audit-delete-confirm-btn-${entry.id}'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.accentDanger,
                              foregroundColor: colors.surfaceRaised,
                            ),
                            onPressed: isDeleting ? null : onConfirmDelete,
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
