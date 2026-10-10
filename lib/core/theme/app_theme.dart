import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text.dart';

/// The one theme of the app: dark, flat, built only from docs/DESIGN.md
/// tokens. No seed colour, no elevation, no Roboto.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.signal,
    onPrimary: AppColors.onLight,
    secondary: AppColors.tile,
    onSecondary: AppColors.onLight,
    tertiary: AppColors.tile,
    onTertiary: AppColors.onLight,
    error: AppColors.alert,
    onError: AppColors.onLight,
    surface: AppColors.bg,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    surfaceContainerLowest: AppColors.bgDeep,
    surfaceContainerLow: AppColors.surfaceNav,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainerHighest: AppColors.surface,
    outline: AppColors.border,
    outlineVariant: AppColors.border,
    shadow: Colors.transparent,
    scrim: AppColors.bgDeep,
    surfaceTint: Colors.transparent,
    inverseSurface: AppColors.text,
    onInverseSurface: AppColors.bg,
    inversePrimary: AppColors.onLight,
  );

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: AppColors.border),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: AppColors.bg,
    fontFamily: AppText.body,
    textTheme: const TextTheme(
      displayLarge: AppText.countdown,
      displayMedium: AppText.timeBig,
      displaySmall: AppText.hero,
      headlineMedium: AppText.screenTitle,
      titleLarge: AppText.screenTitle,
      titleMedium: AppText.bodyStrong,
      titleSmall: AppText.label,
      bodyLarge: AppText.bodyLarge,
      bodyMedium: AppText.bodyMedium,
      bodySmall: AppText.label,
      labelLarge: AppText.button,
      labelMedium: AppText.label,
      labelSmall: AppText.navLabel,
    ),
    splashFactory: InkRipple.splashFactory,
    splashColor: AppColors.text.withValues(alpha: 0.06),
    highlightColor: Colors.transparent,
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppText.screenTitle,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.signal,
      selectionColor: AppColors.signal.withValues(alpha: 0.35),
      selectionHandleColor: AppColors.signal,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: AppText.bodyLarge.copyWith(color: AppColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.signal, width: 1.5),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.alert, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surface,
      contentTextStyle: AppText.bodyMedium,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
  );
}
