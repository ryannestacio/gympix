import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_theme_extensions.dart';

/// Tokens de layout e temas Material 3 alinhados ao `DESIGN.md` do **GymPix**.
class AppTheme {
  AppTheme._();

  // --- Border Radius (`DESIGN.md` `rounded`) ---
  static const double radiusNone = 0;
  static const double radiusXs = 0;
  static const double radiusSm = 0;
  static const double radiusMd = 0;
  static const double radiusLg = 0;
  static const double radiusXl = 0;
  static const double radiusFull = 0;

  // --- Spacing (base 4px) ---
  static const double spacingXxs = 4;
  static const double spacingXs = 8;
  static const double spacingSm = 12;
  static const double spacingMd = 16;
  static const double spacingLg = 24;
  static const double spacingXl = 32;
  static const double spacingXxl = 48;

  static const String fontFamily = 'Geist';
  static const List<String> fontFamilyFallback = [
    '-apple-system',
    'BlinkMacSystemFont',
    'Segoe UI',
    'Roboto',
    'sans-serif',
  ];

  // --- Light theme (GymPix catalogue mode) ---
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: Color(0xFFEBEBED),
      onPrimaryContainer: AppColors.primaryDeep,
      secondary: AppColors.graphite,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.surfaceSoft,
      onSecondaryContainer: AppColors.ink,
      surface: AppColors.surfaceCard,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.mute,
      surfaceContainerLow: AppColors.surfaceSoft,
      surfaceContainerHighest: Color(0xFFE4E4E7),
      outline: AppColors.hairlineLight,
      outlineVariant: AppColors.hairlineLight,
      error: AppColors.accentDanger,
      onError: Colors.white,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: AppColors.canvasLight,
      ext: AppThemeExtensions.light,
      isDark: false,
    );
  }

  // --- Dark theme (GymPix stark black storytelling canvas) ---
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.primaryBright,
      onPrimary: AppColors.canvasDark,
      primaryContainer: Color(0xFF30343B),
      onPrimaryContainer: Color(0xFFF4F4F5),
      secondary: AppColors.onDarkMuteOpaque,
      onSecondary: AppColors.canvasDark,
      secondaryContainer: AppColors.surfaceElevated,
      onSecondaryContainer: AppColors.onDark,
      surface: AppColors.surfaceElevated,
      onSurface: AppColors.onDark,
      onSurfaceVariant: AppColors.onDarkMuteOpaque,
      surfaceContainerLow: AppColors.surfaceDeep,
      surfaceContainer: AppColors.surfaceElevated,
      surfaceContainerHigh: Color(0xFF1F2226),
      surfaceContainerHighest: Color(0xFF26292E),
      outline: AppColors.hairlineDarkOpaque,
      outlineVariant: Color(0xFF1F2226),
      error: AppColors.accentDanger,
      onError: Colors.white,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: AppColors.canvasDark,
      ext: AppThemeExtensions.dark,
      isDark: true,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required AppThemeExtensions ext,
    required bool isDark,
  }) {
    final hairline = isDark ? AppColors.hairlineDark : AppColors.hairlineLight;
    final inputBorderColor = isDark
        ? AppColors.hairlineDarkOpaque
        : AppColors.inputBorder;
    final outlineButtonBorderColor = isDark
        ? AppColors.hairlineDarkOpaque
        : AppColors.inputBorder;

    const buttonShape = RoundedRectangleBorder();
    return ThemeData(
      dataTableTheme: DataTableThemeData(
        horizontalMargin: spacingMd,
        columnSpacing: spacingLg,
        headingRowHeight: 44,
        dataRowMinHeight: 44,
        headingRowColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        headingTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
        dataTextStyle: TextStyle(
          fontSize: 14,
          color: scheme.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      useMaterial3: true,
      hoverColor: scheme.onSurface.withValues(alpha: 0.04),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(shape: buttonShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: buttonShape, elevation: 0),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(shape: buttonShape),
      ),
      checkboxTheme: const CheckboxThemeData(shape: buttonShape),
      datePickerTheme: DatePickerThemeData(
        shape: buttonShape,
        backgroundColor: scheme.surface,
      ),
      snackBarTheme: const SnackBarThemeData(shape: buttonShape),
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      extensions: [ext],
      scaffoldBackgroundColor: scaffoldBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: hairline),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: isDark ? AppColors.surfaceElevated : AppColors.canvasLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: AppColors.accentYellow, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(
            horizontal: spacingMd,
            vertical: 10,
          ),
          shape: buttonShape,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.45),
          disabledForegroundColor: scheme.onPrimary,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(
            horizontal: spacingMd,
            vertical: 10,
          ),
          shape: buttonShape,
          side: BorderSide(color: outlineButtonBorderColor),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        highlightElevation: 0,
        shape: buttonShape,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      chipTheme: ChipThemeData(
        shape: buttonShape,
        side: BorderSide(color: hairline),
        backgroundColor: isDark
            ? AppColors.surfaceElevated
            : AppColors.surfaceSoft,
      ),
      dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          side: BorderSide(color: hairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: hairline),
        ),
      ),
      textTheme: _textTheme(scheme.onSurface, scheme.onSurfaceVariant),
    );
  }

  static TextTheme _textTheme(Color onSurface, Color onSurfaceVariant) {
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 48,
        fontWeight: FontWeight.w500,
        height: 1.05,
        letterSpacing: -0.96,
        color: onSurface,
      ),
      displayMedium: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w500,
        height: 1.15,
        letterSpacing: -0.40,
        color: onSurface,
      ),
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w500,
        height: 1.19,
        letterSpacing: -0.32,
        color: onSurface,
      ),
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.19,
        letterSpacing: -0.32,
        color: onSurface,
      ),
      headlineMedium: TextStyle(
        fontFeatures: const [FontFeature.tabularFigures()],
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.24,
        color: onSurface,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.30,
        letterSpacing: -0.20,
        color: onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.30,
        letterSpacing: 0,
        color: onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.50,
        letterSpacing: 0.16,
        color: onSurface,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.43,
        letterSpacing: 0,
        color: onSurface,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.50,
        letterSpacing: 0.24,
        color: onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.43,
        letterSpacing: 0,
        color: onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.40,
        letterSpacing: 0,
        color: onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.43,
        letterSpacing: 0.24,
        color: onSurface,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.40,
        color: onSurfaceVariant,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.40,
        letterSpacing: 0.4,
        color: onSurfaceVariant,
      ),
    );
  }
}
