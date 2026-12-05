import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for FinTrack's Quiet Sovereign Ledger theme (`DESIGN.md`).
@immutable
class FinTrackColors extends ThemeExtension<FinTrackColors> {
  const FinTrackColors({
    required this.surfaceBase,
    required this.surfaceRaised,
    required this.surfaceSubtle,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.borderHairline,
    required this.accentPrimary,
    required this.accentPrimaryInk,
    required this.accentLiquid,
    required this.accentLocked,
    required this.accentDanger,
  });

  final Color surfaceBase;
  final Color surfaceRaised;
  final Color surfaceSubtle;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color borderHairline;
  final Color accentPrimary;
  final Color accentPrimaryInk;
  final Color accentLiquid;
  final Color accentLocked;
  final Color accentDanger;

  static const light = FinTrackColors(
    surfaceBase: Color(0xFFF7F6F2),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEFECE6),
    inkPrimary: Color(0xFF141A18),
    inkSecondary: Color(0xFF5B6460),
    inkMuted: Color(0xFF8B938F),
    borderHairline: Color(0xFFE3DFD6),
    accentPrimary: Color(0xFF0F766E),
    accentPrimaryInk: Color(0xFFFFFFFF),
    accentLiquid: Color(0xFF0F766E),
    accentLocked: Color(0xFFB45309),
    accentDanger: Color(0xFFB91C1C),
  );

  static const dark = FinTrackColors(
    surfaceBase: Color(0xFF0F1413),
    surfaceRaised: Color(0xFF171E1C),
    surfaceSubtle: Color(0xFF202926),
    inkPrimary: Color(0xFFF2F4F2),
    inkSecondary: Color(0xFF9FA9A4),
    inkMuted: Color(0xFF6B7671),
    borderHairline: Color(0xFF28332F),
    accentPrimary: Color(0xFF2DD4BF),
    accentPrimaryInk: Color(0xFF09211E),
    accentLiquid: Color(0xFF2DD4BF),
    accentLocked: Color(0xFFF59E0B),
    accentDanger: Color(0xFFF87171),
  );

  /// Returns the [FinTrackColors] extension from [context], falling back by brightness.
  static FinTrackColors of(BuildContext context) {
    final ext = Theme.of(context).extension<FinTrackColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  FinTrackColors copyWith({
    Color? surfaceBase,
    Color? surfaceRaised,
    Color? surfaceSubtle,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? borderHairline,
    Color? accentPrimary,
    Color? accentPrimaryInk,
    Color? accentLiquid,
    Color? accentLocked,
    Color? accentDanger,
  }) {
    return FinTrackColors(
      surfaceBase: surfaceBase ?? this.surfaceBase,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      borderHairline: borderHairline ?? this.borderHairline,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentPrimaryInk: accentPrimaryInk ?? this.accentPrimaryInk,
      accentLiquid: accentLiquid ?? this.accentLiquid,
      accentLocked: accentLocked ?? this.accentLocked,
      accentDanger: accentDanger ?? this.accentDanger,
    );
  }

  @override
  FinTrackColors lerp(ThemeExtension<FinTrackColors>? other, double t) {
    if (other is! FinTrackColors) return this;
    return FinTrackColors(
      surfaceBase: Color.lerp(surfaceBase, other.surfaceBase, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      borderHairline: Color.lerp(borderHairline, other.borderHairline, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentPrimaryInk:
          Color.lerp(accentPrimaryInk, other.accentPrimaryInk, t)!,
      accentLiquid: Color.lerp(accentLiquid, other.accentLiquid, t)!,
      accentLocked: Color.lerp(accentLocked, other.accentLocked, t)!,
      accentDanger: Color.lerp(accentDanger, other.accentDanger, t)!,
    );
  }
}

/// Theme factory and typography helpers for FinTrack.
class AppTheme {
  AppTheme._();

  static const double radiusSm = 8;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double minTapTarget = 48;

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// Light mode theme (`Warm Stone`).
  static ThemeData light() => _build(
        brightness: Brightness.light,
        tokens: FinTrackColors.light,
      );

  /// Dark mode theme (`Deep Forest Slate`).
  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        tokens: FinTrackColors.dark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required FinTrackColors tokens,
  }) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accentPrimary,
      onPrimary: tokens.accentPrimaryInk,
      secondary: tokens.accentLiquid,
      onSecondary: tokens.accentPrimaryInk,
      error: tokens.accentDanger,
      onError: tokens.surfaceRaised,
      surface: tokens.surfaceRaised,
      onSurface: tokens.inkPrimary,
      surfaceContainerHighest: tokens.surfaceSubtle,
      onSurfaceVariant: tokens.inkSecondary,
      outline: tokens.borderHairline,
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.surfaceBase,
      extensions: [tokens],
    );

    final textTheme = baseTheme.textTheme.copyWith(
      displaySmall: baseTheme.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: tokens.inkPrimary,
        fontFeatures: tabularFigures,
        letterSpacing: -0.5,
      ),
      titleLarge: baseTheme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: tokens.inkPrimary,
      ),
      titleMedium: baseTheme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: tokens.inkPrimary,
        fontFeatures: tabularFigures,
      ),
      bodyLarge: baseTheme.textTheme.bodyLarge?.copyWith(
        color: tokens.inkPrimary,
      ),
      bodyMedium: baseTheme.textTheme.bodyMedium?.copyWith(
        color: tokens.inkSecondary,
      ),
      bodySmall: baseTheme.textTheme.bodySmall?.copyWith(
        color: tokens.inkMuted,
      ),
    );

    return baseTheme.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surfaceBase,
        foregroundColor: tokens.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaceRaised,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: tokens.borderHairline),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.borderHairline,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.accentPrimary,
          foregroundColor: tokens.accentPrimaryInk,
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.inkPrimary,
          side: BorderSide(color: tokens.borderHairline),
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.accentPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(minTapTarget, minTapTarget),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: tokens.borderHairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: tokens.borderHairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: tokens.accentPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: tokens.accentDanger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: tokens.accentDanger, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusLg),
          ),
        ),
      ),
    );
  }
}
