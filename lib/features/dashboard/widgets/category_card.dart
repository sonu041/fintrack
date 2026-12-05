import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/animated_inr_text.dart';
import '../../../domain/portfolio/portfolio_aggregator.dart';
import '../../categories/category_visuals.dart';

/// Interactive Dashboard card for an active asset category displaying its
/// badge, `Liquid`/`Locked` pill, staleness chip, tabular INR valuation, and
/// an isolated `>= 48x48dp` `+` quick check-in button.
class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.item,
    this.onTap,
    this.onQuickCheckIn,
  });

  final CategoryDashboardItem item;

  /// Optional Story 4 seam to open Category Detail.
  final VoidCallback? onTap;

  /// Optional Story 3 seam to open the Inline `+` Check-In Sheet.
  final VoidCallback? onQuickCheckIn;

  void _showPlaceholderFeedback(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final category = item.category;
    final textTheme = Theme.of(context).textTheme;

    final handleCardTap = onTap ??
        () => _showPlaceholderFeedback(
              context,
              'Category detail for ${category.name} will open here.',
            );
    final handleQuickCheckIn = onQuickCheckIn ??
        () => _showPlaceholderFeedback(
              context,
              'Quick check-in for ${category.name} will open here.',
            );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: handleCardTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CategoryBadge(
                colorHex: category.colorHex,
                iconKey: category.iconKey,
                fallbackColor: colors.accentPrimary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final effectiveScale =
                        MediaQuery.textScalerOf(context).scale(16) / 16.0;

                    final nameWidget = Text(
                      category.name,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                      ),
                    );
                    final amountWidget = AnimatedInrText(
                      amount: item.effectiveAmount,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    );
                    final pillsWidget = Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        LiquidityPill(liquidity: category.liquidity),
                        _StalenessChip(label: item.stalenessLabel),
                      ],
                    );

                    if (effectiveScale > 1.2) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          nameWidget,
                          const SizedBox(height: 4),
                          amountWidget,
                          const SizedBox(height: 8),
                          pillsWidget,
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: constraints.maxWidth,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              nameWidget,
                              amountWidget,
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        pillsWidget,
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              _QuickCheckInButton(
                categoryName: category.name,
                onPressed: handleQuickCheckIn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StalenessChip extends StatelessWidget {
  const _StalenessChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.inkSecondary,
              fontFeatures: AppTheme.tabularFigures,
            ),
      ),
    );
  }
}

class _QuickCheckInButton extends StatelessWidget {
  const _QuickCheckInButton({
    required this.categoryName,
    required this.onPressed,
  });

  final String categoryName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);

    return Semantics(
      button: true,
      label: 'Add check-in for $categoryName',
      child: Tooltip(
        message: 'Quick check-in for $categoryName',
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppTheme.minTapTarget,
            minHeight: AppTheme.minTapTarget,
          ),
          child: Material(
            color: colors.surfaceSubtle,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: AppTheme.minTapTarget,
                height: AppTheme.minTapTarget,
                child: Icon(
                  Icons.add_rounded,
                  color: colors.accentPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
