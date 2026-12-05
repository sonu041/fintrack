import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/db/tables.dart';

/// Curated calm ledger swatch hex codes for categories.
const List<String> kCategorySwatches = [
  '#0F766E',
  '#1D4ED8',
  '#0E7490',
  '#B45309',
  '#6D28D9',
  '#334155',
];

/// Optional subtle Material icons keyed for persistence in `categories.icon_key`.
const Map<String, IconData> kCategoryIcons = {
  'account_balance': Icons.account_balance_outlined,
  'trending_up': Icons.trending_up_rounded,
  'pie_chart': Icons.pie_chart_outline_rounded,
  'lock': Icons.lock_outline_rounded,
  'savings': Icons.savings_outlined,
  'diamond': Icons.diamond_outlined,
};

/// Parses a `#RRGGBB` hex string into a [Color], falling back to [fallback].
Color parseCategoryColor(String? hex, Color fallback) {
  if (hex == null || hex.isEmpty) return fallback;
  final normalized = hex.startsWith('#') ? hex.substring(1) : hex;
  if (normalized.length != 6) return fallback;
  final value = int.tryParse(normalized, radix: 16);
  if (value == null) return fallback;
  return Color(0xFF000000 | value);
}

/// Resolves a persisted `icon_key` to its Material [IconData], if registered.
IconData? resolveCategoryIcon(String? iconKey) {
  if (iconKey == null || iconKey.isEmpty) return null;
  return kCategoryIcons[iconKey];
}

/// Adjusts dark swatch colors slightly in dark mode so dots/icons stay legible.
Color adaptiveSwatchColor(Color base, Brightness brightness) {
  if (brightness == Brightness.light) return base;
  final hsl = HSLColor.fromColor(base);
  if (hsl.lightness < 0.55) {
    return hsl.withLightness(0.62).toColor();
  }
  return base;
}

/// Quiet circular visual badge showing a category's swatch dot or subtle icon.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.colorHex,
    required this.iconKey,
    required this.fallbackColor,
    this.size = 38,
  });

  final String? colorHex;
  final String? iconKey;
  final Color fallbackColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final rawColor = parseCategoryColor(colorHex, fallbackColor);
    final accent = adaptiveSwatchColor(rawColor, brightness);
    final icon = resolveCategoryIcon(iconKey);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: brightness == Brightness.dark ? 0.18 : 0.12),
        shape: BoxShape.circle,
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
        ),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: size * 0.48, color: accent)
          : Container(
              width: size * 0.32,
              height: size * 0.32,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
            ),
    );
  }
}

/// Restrained pill indicating `Liquid` vs `Locked` asset classification.
class LiquidityPill extends StatelessWidget {
  const LiquidityPill({super.key, required this.liquidity});

  final LiquidityType liquidity;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final isLiquid = liquidity == LiquidityType.liquid;
    final accent = isLiquid ? colors.accentLiquid : colors.accentLocked;
    final label = isLiquid ? 'Liquid' : 'Locked';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? 0.16 : 0.10,
        ),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
      ),
    );
  }
}
