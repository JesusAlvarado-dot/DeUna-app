import 'package:flutter/material.dart';

import 'tokens.dart';

/// Tema de DEUNA (Material 3) construido sobre los tokens de `tokens.dart`.
abstract final class AppTheme {
  static const fontFamily = 'PlusJakartaSans';

  static const _scheme = ColorScheme(
    brightness: Brightness.light,
    primary: DeunaColors.coral,
    onPrimary: Colors.white,
    primaryContainer: DeunaColors.coralSoft,
    onPrimaryContainer: DeunaColors.onCoralSoft,
    secondary: DeunaColors.forest,
    onSecondary: Colors.white,
    secondaryContainer: DeunaColors.forestSoft,
    onSecondaryContainer: DeunaColors.onForestSoft,
    tertiary: DeunaColors.amber,
    onTertiary: Colors.white,
    tertiaryContainer: DeunaColors.amberSoft,
    onTertiaryContainer: Color(0xFF4A2504),
    error: DeunaColors.danger,
    onError: Colors.white,
    errorContainer: DeunaColors.dangerSoft,
    onErrorContainer: Color(0xFF55160C),
    surface: DeunaColors.cream,
    onSurface: DeunaColors.ink,
    onSurfaceVariant: DeunaColors.inkMuted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF7F3EE),
    surfaceContainer: DeunaColors.sand,
    surfaceContainerHigh: Color(0xFFECE7E0),
    surfaceContainerHighest: DeunaColors.sandDeep,
    outline: DeunaColors.lineStrong,
    outlineVariant: DeunaColors.line,
    inverseSurface: DeunaColors.ink,
    onInverseSurface: DeunaColors.cream,
    inversePrimary: DeunaColors.coralBright,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static TextTheme _textTheme(Color color) {
    TextStyle s(double size, FontWeight weight, {double? height, double? spacing}) => TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: color,
    );
    return TextTheme(
      displayLarge: s(48, FontWeight.w800, height: 1.05, spacing: -1.5),
      displayMedium: s(40, FontWeight.w800, height: 1.08, spacing: -1.2),
      displaySmall: s(32, FontWeight.w800, height: 1.1, spacing: -0.8),
      headlineLarge: s(28, FontWeight.w800, height: 1.15, spacing: -0.6),
      headlineMedium: s(24, FontWeight.w700, height: 1.2, spacing: -0.4),
      headlineSmall: s(20, FontWeight.w700, height: 1.25, spacing: -0.2),
      titleLarge: s(18, FontWeight.w700, height: 1.3),
      titleMedium: s(16, FontWeight.w600, height: 1.35),
      titleSmall: s(14, FontWeight.w600, height: 1.35),
      bodyLarge: s(16, FontWeight.w400, height: 1.5),
      bodyMedium: s(14, FontWeight.w400, height: 1.45),
      bodySmall: s(12.5, FontWeight.w400, height: 1.4),
      labelLarge: s(15, FontWeight.w700, spacing: 0.1),
      labelMedium: s(13, FontWeight.w600),
      labelSmall: s(11.5, FontWeight.w600, spacing: 0.2),
    );
  }

  static ThemeData light() {
    const scheme = _scheme;
    final text = _textTheme(scheme.onSurface);
    final roundedMd = RoundedRectangleBorder(borderRadius: BorderRadius.circular(DeunaRadius.md));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: roundedMd,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: roundedMd,
          side: BorderSide(color: scheme.outline),
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: roundedMd,
          textStyle: text.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DeunaRadius.md),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DeunaRadius.md),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DeunaRadius.md),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DeunaRadius.md),
          borderSide: BorderSide(color: scheme.error),
        ),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeunaRadius.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surfaceContainerLowest,
        selectedColor: scheme.onSurface,
        secondarySelectedColor: scheme.onSurface,
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium?.copyWith(color: scheme.surface),
        checkmarkColor: scheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.primaryContainer,
        selectedLabelTextStyle: text.labelMedium,
        unselectedLabelTextStyle: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(DeunaRadius.xl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DeunaRadius.lg)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: roundedMd,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      listTileTheme: ListTileThemeData(shape: roundedMd, iconColor: scheme.onSurfaceVariant),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.onSurface,
          selectedForegroundColor: scheme.surface,
          textStyle: text.labelMedium,
        ),
      ),
    );
  }
}
