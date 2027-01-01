import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/core/theme/app_colors.dart';
import 'package:gympix/core/theme/app_theme.dart';
import 'package:gympix/core/theme/app_theme_extensions.dart';

void main() {
  group('Revolut DESIGN.md tokens', () {
    test('AppColors expõe paleta oficial do Revolut', () {
      expect(AppColors.primary, const Color(0xFF494FDF));
      expect(AppColors.primaryBright, const Color(0xFF4F55F1));
      expect(AppColors.canvasDark, const Color(0xFF000000));
      expect(AppColors.surfaceElevated, const Color(0xFF16181A));
      expect(AppColors.surfaceSoft, const Color(0xFFF4F4F4));
      expect(AppColors.ink, const Color(0xFF191C1F));
      expect(AppColors.accentTeal, const Color(0xFF00A87E));
      expect(AppColors.accentWarning, const Color(0xFFEC7E00));
      expect(AppColors.accentDanger, const Color(0xFFE23B4A));
    });

    test('AppTheme.dark usa canvas preto puro, elevação zero e botões pill', () {
      final theme = AppTheme.dark();

      expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(theme.colorScheme.surface, const Color(0xFF16181A));
      expect(theme.colorScheme.primary, const Color(0xFF4F55F1));
      expect(theme.colorScheme.error, const Color(0xFFE23B4A));
      expect(theme.colorScheme.outline, AppColors.hairlineDarkOpaque);
      expect(theme.cardTheme.elevation, 0);
      expect(theme.dialogTheme.elevation, 0);
      expect(theme.bottomSheetTheme.elevation, 0);

      final filledShape = theme.filledButtonTheme.style?.shape?.resolve({});
      final outlinedShape = theme.outlinedButtonTheme.style?.shape?.resolve({});
      expect(filledShape, isA<StadiumBorder>());
      expect(outlinedShape, isA<StadiumBorder>());
    });

    test('AppTheme.light usa surface-soft, cobalt violet e elevação zero', () {
      final theme = AppTheme.light();

      expect(theme.scaffoldBackgroundColor, const Color(0xFFF4F4F4));
      expect(theme.colorScheme.primary, const Color(0xFF494FDF));
      expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.onSurface, const Color(0xFF191C1F));
      expect(theme.cardTheme.elevation, 0);

      final filledShape = theme.filledButtonTheme.style?.shape?.resolve({});
      expect(filledShape, isA<StadiumBorder>());
    });

    testWidgets('AppThemeExtensions.of faz fallback seguro sem extensão', (
      WidgetTester tester,
    ) async {
      late AppThemeExtensions lightExt;
      late AppThemeExtensions darkExt;
      late AppThemeExtensions fallbackLightExt;
      late AppThemeExtensions fallbackDarkExt;

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) {
              lightExt = AppThemeExtensions.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) {
              darkExt = AppThemeExtensions.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: ThemeData.light(),
          home: Builder(
            builder: (context) {
              fallbackLightExt = AppThemeExtensions.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: ThemeData.dark(),
          home: Builder(
            builder: (context) {
              fallbackDarkExt = AppThemeExtensions.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(lightExt.success, AppColors.accentLightGreen);
      expect(darkExt.success, AppColors.accentTeal);
      expect(fallbackLightExt.success, AppColors.accentLightGreen);
      expect(fallbackDarkExt.success, AppColors.accentTeal);
    });
  });
}
