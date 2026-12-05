import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/animated_inr_text.dart';
import '../../../domain/portfolio/portfolio_aggregator.dart';

/// Hero Net Worth summary card displaying carry-forward INR total, proportional
/// `Liquid` vs. `Locked` allocation bar, and a non-intrusive trend chart slot
/// for Story 4.
class HeroWorthCard extends StatelessWidget {
  const HeroWorthCard({
    super.key,
    required this.snapshot,
    this.trendChartSlot,
  });

  final DashboardSnapshot snapshot;

  /// Optional Story 4 interactive `ValuationTrendChart` seam.
  final Widget? trendChartSlot;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasWorth = snapshot.totalWorth > 0;

    final int liquidTenths;
    final int lockedTenths;
    if (hasWorth) {
      liquidTenths = ((snapshot.liquidTotal / snapshot.totalWorth) * 1000)
          .round()
          .clamp(0, 1000);
      lockedTenths = 1000 - liquidTenths;
    } else {
      liquidTenths = 0;
      lockedTenths = 0;
    }

    final liquidLabel = hasWorth
        ? 'Liquid ${InrFormatter.format(snapshot.liquidTotal)} (${(liquidTenths / 10).toStringAsFixed(1)}%)'
        : 'Liquid ${InrFormatter.format(0)}';
    final lockedLabel = hasWorth
        ? 'Locked ${InrFormatter.format(snapshot.lockedTotal)} (${(lockedTenths / 10).toStringAsFixed(1)}%)'
        : 'Locked ${InrFormatter.format(0)}';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(color: colors.borderHairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Total Net Worth',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
                Text(
                  'As of ${formatDisplayDate(snapshot.asOfDate)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.inkSecondary,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedInrText(
              amount: snapshot.totalWorth,
              style: textTheme.displaySmall?.copyWith(
                fontFeatures: AppTheme.tabularFigures,
                color: colors.inkPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _LiquiditySplitBar(
              liquidTotal: snapshot.liquidTotal,
              lockedTotal: snapshot.lockedTotal,
              totalWorth: snapshot.totalWorth,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _LegendItem(
                  dotColor: colors.accentLiquid,
                  label: liquidLabel,
                ),
                _LegendItem(
                  dotColor: colors.accentLocked,
                  label: lockedLabel,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (trendChartSlot != null)
              KeyedSubtree(
                key: const Key('hero-trend-chart-slot'),
                child: trendChartSlot!,
              )
            else
              _TrendChartSlotPlaceholder(colors: colors),
          ],
        ),
      ),
    );
  }
}

class _LiquiditySplitBar extends StatelessWidget {
  const _LiquiditySplitBar({
    required this.liquidTotal,
    required this.lockedTotal,
    required this.totalWorth,
  });

  final double liquidTotal;
  final double lockedTotal;
  final double totalWorth;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);

    if (totalWorth <= 0) {
      return Container(
        key: const Key('liquidity-split-bar-empty'),
        height: 10,
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(9999),
        ),
      );
    }

    final hasLiquid = liquidTotal > 0;
    final hasLocked = lockedTotal > 0;

    return ClipRRect(
      key: const Key('liquidity-split-bar'),
      borderRadius: BorderRadius.circular(9999),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            if (hasLiquid)
              Expanded(
                flex: hasLocked
                    ? ((liquidTotal / totalWorth) * 1000).round().clamp(1, 999)
                    : 1000,
                child: Container(color: colors.accentLiquid),
              ),
            if (hasLiquid && hasLocked)
              Container(width: 2, color: colors.surfaceRaised),
            if (hasLocked)
              Expanded(
                flex: hasLiquid
                    ? (1000 -
                            ((liquidTotal / totalWorth) * 1000)
                                .round()
                                .clamp(1, 999))
                        .clamp(1, 999)
                    : 1000,
                child: Container(color: colors.accentLocked),
              ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.dotColor,
    required this.label,
  });

  final Color dotColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.inkSecondary,
                  fontWeight: FontWeight.w500,
                  fontFeatures: AppTheme.tabularFigures,
                ),
          ),
        ),
      ],
    );
  }
}

class _TrendChartSlotPlaceholder extends StatelessWidget {
  const _TrendChartSlotPlaceholder({required this.colors});

  final FinTrackColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('hero-trend-chart-slot'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Row(
        children: [
          Icon(
            Icons.show_chart_rounded,
            size: 18,
            color: colors.inkSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Actual valuation trend · 100% offline local ledger',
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
