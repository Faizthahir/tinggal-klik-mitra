import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  // Compatibility aliases for existing product screens during the design-foundation phase.
  static const teal = AppColors.primary;
  static const darkTeal = AppColors.primaryDark;
  static const mint = AppColors.primaryContainer;
  static const mintText = AppColors.onPrimaryContainer;
  static const chartBar = AppColors.chartBar;
  static const occupiedBorder = AppColors.roomOccupiedBorder;
  static const orange = AppColors.accent;
  static const rating = AppColors.star;
  static const canvas = AppColors.background;
  static const textPrimary = AppColors.textPrimary;
  static const textSecondary = AppColors.textSecondary;
  static const border = AppColors.border;
  static const sheetHandle = AppColors.handle;
  static const success = AppColors.success;
  static const successContainer = AppColors.successBg;
  static const warning = AppColors.warning;
  static const warningContainer = AppColors.warningBg;
  static const error = AppColors.error;
  static const errorContainer = AppColors.errorBg;
  static const info = AppColors.info;
  static const infoContainer = AppColors.infoBg;

  static const _r12 = 12.0;
  static const _r14 = 14.0;
  static const _r16 = 16.0;
  static const _r24 = 24.0;

  static ThemeData light() {
    final colors = ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.surface,
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.onPrimaryContainer,
      secondary: AppColors.accent,
      onSecondary: AppColors.surface,
      tertiary: AppColors.chartBar,
      error: AppColors.error,
      onError: AppColors.surface,
      errorContainer: AppColors.errorBg,
      onErrorContainer: AppColors.error,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.background,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
      scrim: AppColors.scrim,
      inverseSurface: AppColors.textPrimary,
      onInverseSurface: AppColors.surface,
      inversePrimary: AppColors.primaryContainer,
      surfaceTint: AppColors.primary,
    );
    final inter = GoogleFonts.interTextTheme();
    final textTheme = inter.copyWith(
      displayLarge: inter.displayLarge
          ?.copyWith(fontSize: 22, height: 1.2, fontWeight: FontWeight.w600),
      displayMedium: inter.displayMedium
          ?.copyWith(fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
      displaySmall: inter.displaySmall
          ?.copyWith(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600),
      headlineLarge: inter.headlineLarge
          ?.copyWith(fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
      headlineMedium: inter.headlineMedium
          ?.copyWith(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600),
      headlineSmall: inter.headlineSmall
          ?.copyWith(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600),
      titleLarge: inter.titleLarge
          ?.copyWith(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600),
      titleMedium: inter.titleMedium
          ?.copyWith(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600),
      titleSmall: inter.titleSmall
          ?.copyWith(fontSize: 14, height: 1.4, fontWeight: FontWeight.w600),
      bodyLarge: inter.bodyLarge
          ?.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w400),
      bodyMedium: inter.bodyMedium
          ?.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w400),
      bodySmall: inter.bodySmall
          ?.copyWith(fontSize: 12, height: 1.4, fontWeight: FontWeight.w400),
      labelLarge: inter.labelLarge
          ?.copyWith(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500),
      labelMedium: inter.labelMedium
          ?.copyWith(fontSize: 12, height: 1.4, fontWeight: FontWeight.w500),
      labelSmall: inter.labelSmall
          ?.copyWith(fontSize: 12, height: 1.4, fontWeight: FontWeight.w500),
    );
    const buttonShape = RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(_r12)));
    const buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, 48)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20)),
      shape: WidgetStatePropertyAll(buttonShape),
      textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: AppColors.background,
      dividerColor: AppColors.border,
      textTheme: textTheme.apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.surface,
        centerTitle: false,
        elevation: 0,
        titleTextStyle:
            textTheme.titleLarge?.copyWith(color: AppColors.surface),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: buttonStyle.copyWith(
              backgroundColor: const WidgetStatePropertyAll(AppColors.accent),
              foregroundColor:
                  const WidgetStatePropertyAll(AppColors.surface))),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: buttonStyle.copyWith(
              backgroundColor: const WidgetStatePropertyAll(AppColors.primary),
              foregroundColor:
                  const WidgetStatePropertyAll(AppColors.surface))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: buttonStyle.copyWith(
              foregroundColor: const WidgetStatePropertyAll(AppColors.primary),
              side: const WidgetStatePropertyAll(
                  BorderSide(color: AppColors.primary)))),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: AppColors.primary)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_r14),
            borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_r14),
            borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_r14),
            borderSide: const BorderSide(color: AppColors.primary)),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: const BorderSide(color: AppColors.border),
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primaryContainer,
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        showCheckmark: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_r16),
            side: const BorderSide(color: AppColors.border)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        modalBarrierColor: AppColors.scrim,
        showDragHandle: true,
        dragHandleColor: AppColors.handle,
        dragHandleSize: Size(40, 4),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(_r24))),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        height: 64,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
            TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        iconTheme: WidgetStatePropertyAll(IconThemeData(size: 20)),
      ),
    );
  }

  static ThemeData dark() {
    final lightTheme = light();
    final colors = lightTheme.colorScheme.copyWith(
      brightness: Brightness.dark,
      primary: AppColors.darkPrimary,
      onPrimary: AppColors.darkBackground,
      primaryContainer: AppColors.darkPrimaryContainer,
      onPrimaryContainer: AppColors.darkTextPrimary,
      secondary: AppColors.darkPrimary,
      onSecondary: AppColors.darkBackground,
      tertiary: AppColors.darkPrimary,
      error: AppColors.darkError,
      onError: AppColors.darkBackground,
      errorContainer: AppColors.darkSurfaceHigh,
      onErrorContainer: AppColors.darkError,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      surfaceContainerHighest: AppColors.darkSurfaceHigh,
      onSurfaceVariant: AppColors.darkTextSecondary,
      outline: AppColors.darkBorder,
      outlineVariant: AppColors.darkBorder,
      scrim: AppColors.scrim,
      inverseSurface: AppColors.darkTextPrimary,
      onInverseSurface: AppColors.darkBackground,
      inversePrimary: AppColors.primary,
      surfaceTint: AppColors.darkPrimary,
    );
    return lightTheme.copyWith(
      brightness: Brightness.dark,
      colorScheme: colors,
      scaffoldBackgroundColor: AppColors.darkBackground,
      dividerColor: AppColors.darkSurfaceHigh,
      textTheme: lightTheme.textTheme.apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
      appBarTheme: lightTheme.appBarTheme.copyWith(
        backgroundColor: AppColors.darkSurfaceHigh,
        foregroundColor: AppColors.darkTextPrimary,
        titleTextStyle: lightTheme.appBarTheme.titleTextStyle
            ?.copyWith(color: AppColors.darkTextPrimary),
      ),
      cardTheme: lightTheme.cardTheme.copyWith(
        color: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_r16),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      inputDecorationTheme: lightTheme.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: AppColors.darkSurfaceHigh,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_r14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_r14),
          borderSide: const BorderSide(color: AppColors.darkPrimary),
        ),
      ),
      navigationBarTheme: lightTheme.navigationBarTheme.copyWith(
        backgroundColor: AppColors.darkSurface,
        indicatorColor: AppColors.darkSurfaceHigh,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 20,
            color:
                selected ? AppColors.darkPrimary : AppColors.darkTextSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color:
                selected ? AppColors.darkPrimary : AppColors.darkTextSecondary,
          );
        }),
      ),
    );
  }
}
