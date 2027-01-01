import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_theme_extensions.dart';

/// Paleta base legada do design system GymPix.
/// Em novos widgets, prefira `Theme.of(context).colorScheme` e [AppThemeExtensions.of].
/// Para raios e espaçamentos, utilize [AppTheme].
abstract class AppColors {
  static const Color primary = Color(0xFF4F6BED);
  static const Color background = Color(0xFFF6F7FB);
  static const Color card = Colors.white;

  static const Color statusPago = Color(0xFF22C55E);
  static const Color statusPendente = Color(0xFFF97316);
  static const Color statusAtrasado = Color(0xFFEF4444);

  static const Color textPrimary = Color(0xFF1A1D2E);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);
}
