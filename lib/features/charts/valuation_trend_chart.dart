import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/portfolio/portfolio_aggregator.dart';

/// Shared actual-only valuation trajectory chart reused across Home Dashboard
/// and Category Detail (`FR-10`, `AD-5`, `DESIGN.md`).
class ValuationTrendChart extends StatefulWidget {
  const ValuationTrendChart({
    super.key,
    required this.series,
    required this.selectedRange,
    required this.onRangeChanged,
    this.accentColor,
  });

  final TrendSeries series;
  final TrendRange selectedRange;
  final ValueChanged<TrendRange> onRangeChanged;
  final Color? accentColor;

  @override
  State<ValuationTrendChart> createState() => _ValuationTrendChartState();
}

class _ValuationTrendChartState extends State<ValuationTrendChart> {
  int? _scrubbedSpotIndex;

  @override
  void didUpdateWidget(covariant ValuationTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.series != widget.series ||
        oldWidget.selectedRange != widget.selectedRange) {
      _scrubbedSpotIndex = null;
    }
  }

  ({double minY, double maxY}) _computeYBounds(List<TrendPoint> points) {
    var minVal = points.first.value;
    var maxVal = points.first.value;
    for (final point in points.skip(1)) {
      if (point.value < minVal) minVal = point.value;
      if (point.value > maxVal) maxVal = point.value;
    }

    final span = maxVal - minVal;
    if (span <= 0) {
      if (maxVal <= 0) {
        return (minY: 0.0, maxY: 1000.0);
      }
      final pad = math.max(maxVal * 0.1, 100.0);
      return (
        minY: math.max(0.0, minVal - pad),
        maxY: maxVal + pad,
      );
    }

    final pad = span * 0.12;
    return (
      minY: math.max(0.0, minVal - pad),
      maxY: maxVal + pad,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final accent = widget.accentColor ?? colors.accentPrimary;
    final series = widget.series;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RangeSelectorBar(
          selectedRange: widget.selectedRange,
          onRangeChanged: widget.onRangeChanged,
          accentColor: accent,
        ),
        const SizedBox(height: 12),
        if (!series.hasPlottableTrend)
          _EmptyTrendState(
            series: series,
            accentColor: accent,
          )
        else
          _buildChartBody(
            context: context,
            colors: colors,
            accent: accent,
            series: series,
            disableAnimations: disableAnimations,
          ),
      ],
    );
  }

  Widget _buildChartBody({
    required BuildContext context,
    required FinTrackColors colors,
    required Color accent,
    required TrendSeries series,
    required bool disableAnimations,
  }) {
    final points = series.points;
    final activeIndex = (_scrubbedSpotIndex != null &&
            _scrubbedSpotIndex! >= 0 &&
            _scrubbedSpotIndex! < points.length)
        ? _scrubbedSpotIndex!
        : points.length - 1;
    final activePoint = points[activeIndex];
    final isScrubbing = _scrubbedSpotIndex != null;

    final bounds = _computeYBounds(points);
    final ySpan = bounds.maxY - bounds.minY;
    final horizontalInterval = math.max(1.0, ySpan / 3);
    final maxX = math.max(
      1.0,
      daysBetweenCalendarDates(series.windowStart, series.windowEnd).toDouble(),
    );

    final spots = [
      for (final point in points) FlSpot(point.dayOffset, point.value),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              isScrubbing
                  ? formatDisplayDate(activePoint.date)
                  : 'Latest · ${formatDisplayDate(activePoint.date)}',
              key: const Key('trend-chart-readout-date'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.inkSecondary,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
            ),
            Text(
              InrFormatter.format(activePoint.value),
              key: const Key('trend-chart-readout-value'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          key: const Key('trend-line-chart'),
          height: 164,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: LineChart(
              duration:
                  disableAnimations ? Duration.zero : const Duration(milliseconds: 220),
              LineChartData(
                minX: 0.0,
                maxX: maxX,
                minY: bounds.minY,
                maxY: bounds.maxY,
                clipData: const FlClipData.none(),
                borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: horizontalInterval,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: colors.borderHairline,
                  strokeWidth: 1,
                ),
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                handleBuiltInTouches: true,
                touchSpotThreshold: 24,
                touchCallback: (event, response) {
                  final touchedSpots = response?.lineBarSpots;
                  if (!event.isInterestedForInteractions ||
                      touchedSpots == null ||
                      touchedSpots.isEmpty) {
                    if (_scrubbedSpotIndex != null) {
                      setState(() => _scrubbedSpotIndex = null);
                    }
                    return;
                  }
                  final index = touchedSpots.first.spotIndex;
                  if (index >= 0 &&
                      index < points.length &&
                      _scrubbedSpotIndex != index) {
                    setState(() => _scrubbedSpotIndex = index);
                  }
                },
                getTouchedSpotIndicator: (barData, spotIndexes) {
                  return spotIndexes.map((_) {
                    return TouchedSpotIndicatorData(
                      FlLine(
                        color: accent.withValues(alpha: 0.4),
                        strokeWidth: 1.5,
                        dashArray: [4, 4],
                      ),
                      FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, bar, index) =>
                            FlDotCirclePainter(
                          radius: 5,
                          color: accent,
                          strokeWidth: 2,
                          strokeColor: colors.surfaceRaised,
                        ),
                      ),
                    );
                  }).toList();
                },
                touchTooltipData: LineTouchTooltipData(
                  maxContentWidth: 180,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  tooltipBorder: BorderSide(color: colors.borderHairline),
                  tooltipPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  getTooltipColor: (_) => colors.surfaceRaised,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final idx = spot.spotIndex;
                      if (idx < 0 || idx >= points.length) return null;
                      final pt = points[idx];
                      return LineTooltipItem(
                        '${formatDisplayDate(pt.date)}\n',
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: colors.inkSecondary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                        children: [
                          TextSpan(
                            text: InrFormatter.format(pt.value),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: colors.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                          ),
                        ],
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: false,
                  color: accent,
                  barWidth: 2.5,
                  isStrokeCapRound: true,
                  isStrokeJoinRound: true,
                  dotData: FlDotData(
                    show: points.length <= 14,
                    getDotPainter: (spot, percent, bar, index) =>
                        FlDotCirclePainter(
                      radius: index == activeIndex ? 4 : 2.5,
                      color: accent,
                      strokeWidth: 1.5,
                      strokeColor: colors.surfaceRaised,
                    ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        accent.withValues(alpha: 0.16),
                        accent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatShortDate(series.windowStart),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.inkMuted,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
            ),
            Text(
              formatShortDate(series.windowEnd),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.inkMuted,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RangeSelectorBar extends StatelessWidget {
  const _RangeSelectorBar({
    required this.selectedRange,
    required this.onRangeChanged,
    required this.accentColor,
  });

  final TrendRange selectedRange;
  final ValueChanged<TrendRange> onRangeChanged;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Wrap(
      spacing: 4,
      runSpacing: 6,
      children: [
        for (final range in TrendRange.values)
          _RangePill(
            key: Key('trend-range-pill-${range.label}'),
            label: range.label,
            selected: range == selectedRange,
            accentColor: accentColor,
            colors: colors,
            isDark: isDark,
            onTap: () => onRangeChanged(range),
          ),
      ],
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final FinTrackColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? accentColor.withValues(alpha: isDark ? 0.22 : 0.14)
        : colors.surfaceSubtle;
    final borderColor =
        selected ? accentColor.withValues(alpha: 0.5) : colors.borderHairline;
    final textColor = selected ? accentColor : colors.inkSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: '$label timeframe',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppTheme.minTapTarget,
          minHeight: AppTheme.minTapTarget,
        ),
        child: Material(
          color: bgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: textColor,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyTrendState extends StatelessWidget {
  const _EmptyTrendState({
    required this.series,
    required this.accentColor,
  });

  final TrendSeries series;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final latestValue = series.latestValue;
    final latestDate = series.latestDate;

    return Container(
      key: const Key('trend-empty-state'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (latestValue != null && latestDate != null) ...[
                  Text(
                    '${InrFormatter.format(latestValue)} · ${formatDisplayDate(latestDate)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  'Log 2+ dates to plot your trend',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.inkSecondary,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
