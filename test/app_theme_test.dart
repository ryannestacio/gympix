import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/core/theme/app_colors.dart';
import 'package:gympix/core/theme/app_theme.dart';
import 'package:gympix/core/theme/app_theme_extensions.dart';

void main() {
  group('GymPix DESIGN.md tokens', () {
    test('AppColors expõe paleta oficial do GymPix', () {
      expect(AppColors.primary, const Color(0xFF1F242D));
      expect(AppColors.primaryBright, const Color(0xFFF4F4F5));
      expect(AppColors.canvasDark, const Color(0xFF000000));
      expect(AppColors.surfaceElevated, const Color(0xFF16181A));
      expect(AppColors.surfaceSoft, const Color(0xFFFAFAFA));
      expect(AppColors.ink, const Color(0xFF1F242D));
      expect(AppColors.accentTeal, const Color(0xFF00A86B));
      expect(AppColors.accentWarning, const Color(0xFFF59E0B));
      expect(AppColors.accentDanger, const Color(0xFFD9264E));
    });

    test(
      'AppTheme.dark usa canvas preto puro, elevação zero e botões retos',
      () {
        final theme = AppTheme.dark();

        expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
        expect(theme.colorScheme.surface, const Color(0xFF16181A));
        expect(theme.colorScheme.primary, const Color(0xFFF4F4F5));
        expect(theme.colorScheme.error, const Color(0xFFD9264E));
        expect(theme.colorScheme.outline, AppColors.hairlineDarkOpaque);
        expect(theme.cardTheme.elevation, 0);
        expect(theme.dialogTheme.elevation, 0);
        expect(theme.bottomSheetTheme.elevation, 0);

        final filledShape = theme.filledButtonTheme.style?.shape?.resolve({});
        final outlinedShape = theme.outlinedButtonTheme.style?.shape?.resolve(
          {},
        );
        expect(filledShape, const RoundedRectangleBorder());
        expect(outlinedShape, const RoundedRectangleBorder());
      },
    );

    test('AppTheme.light usa fundo branco, grafite e elevação zero', () {
      final theme = AppTheme.light();

      expect(theme.scaffoldBackgroundColor, Colors.white);
      expect(theme.colorScheme.primary, const Color(0xFF1F242D));
      expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.onSurface, const Color(0xFF1F242D));
      expect(theme.cardTheme.elevation, 0);

      final filledShape = theme.filledButtonTheme.style?.shape?.resolve({});
      expect(filledShape, const RoundedRectangleBorder());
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
