import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Cores semânticas (status) que não existem no ColorScheme padrão.
class AppThemeExtensions extends ThemeExtension<AppThemeExtensions> {
  const AppThemeExtensions({
    required this.success,
    required this.warning,
    required this.info,
  });

  final Color success;
  final Color warning;
  final Color info;

  static AppThemeExtensions of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppThemeExtensions>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppThemeExtensions copyWith({Color? success, Color? warning, Color? info}) {
    return AppThemeExtensions(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
    );
  }

  @override
  AppThemeExtensions lerp(ThemeExtension<AppThemeExtensions>? other, double t) {
    if (other is! AppThemeExtensions) return this;
    return AppThemeExtensions(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }

  static const AppThemeExtensions light = AppThemeExtensions(
    success: AppColors.accentLightGreen,
    warning: AppColors.accentWarning,
    info: AppColors.accentBlueLink,
  );

  static const AppThemeExtensions dark = AppThemeExtensions(
    success: AppColors.accentTeal,
    warning: AppColors.accentWarning,
    info: AppColors.accentLightBlue,
  );
}
