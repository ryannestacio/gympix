import 'package:flutter/material.dart';

/// Tokens de cor do design system **GymPix** (`DESIGN.md`) adaptados ao GymPix.
///
/// Em novos widgets, prefira `Theme.of(context).colorScheme` e
/// `AppThemeExtensions.of(context)` — recorrendo diretamente a [AppColors]
/// quando precisar de tokens de superfície ou borda hairline específicos.
abstract class AppColors {
  // --- Brand & Accent ---
  static const Color goldText = Color(0xFF85670E);
  static const Color graphite = Color(0xFF1F242D);
  static const Color inputBorder = Color(0xFFD4D4D8);
  static const Color warningText = Color(0xFF894B00);
  static const Color primary = graphite;
  static const Color primaryBright = Color(0xFFF4F4F5);
  static const Color primaryDeep = Color(0xFF3F3F46);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // --- Neutrals / Text ---
  static const Color ink = Color(0xFF1F242D);
  static const Color body = Color(0xFF1F2226);
  static const Color charcoal = Color(0xFF3A3D40);
  static const Color mute = Color(0xFF52525B);
  static const Color ash = Color(0xFF5C5E60);
  static const Color stone = Color(0xFF8D969E);
  static const Color faint = Color(0xFFC9C9CD);
  static const Color onDark = Color(0xFFFFFFFF);
  static const Color onDarkMute = Color(0xB8FFFFFF); // rgba(255,255,255,0.72)
  /// Equivalente opaco para `ColorScheme.dark.onSurfaceVariant`, seguro com `.withValues(alpha:)`.
  static const Color onDarkMuteOpaque = Color(0xFFB8BDC2);

  // --- Surfaces & Hairlines ---
  static const Color canvasLight = Color(0xFFFFFFFF);
  static const Color canvasDark = Color(0xFF000000);
  static const Color surfaceSoft = Color(0xFFFAFAFA);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceDeep = Color(0xFF0A0A0A);
  static const Color surfaceElevated = Color(0xFF16181A);
  static const Color hairlineLight = Color(0xFFD4D4D8);
  static const Color hairlineDark = Color(0x1FFFFFFF); // rgba(255,255,255,0.12)
  /// Equivalente opaco para `ColorScheme.dark.outline`, seguro com `.withValues(alpha:)`.
  static const Color hairlineDarkOpaque = Color(0xFF2C2F33);
  static const Color hairlineStrong = Color(0xFF1F242D);
  static const Color dividerSoft = Color(0x0FFFFFFF); // rgba(255,255,255,0.06)

  // --- Semantic & Product Accents ---
  static const Color accentTeal = Color(0xFF00A86B);
  static const Color accentBlueLink = Color(0xFF5B6BF0);
  static const Color accentLightBlue = Color(0xFF007BC2);
  static const Color accentLightGreen = Color(0xFF006943);
  static const Color accentGreenText = Color(0xFF006400);
  static const Color accentYellow = Color(0xFFC9A227);
  static const Color accentWarning = Color(0xFFF59E0B);
  static const Color accentPink = Color(0xFFE61E49);
  static const Color accentDanger = Color(0xFFD9264E);
  static const Color accentDeepRed = Color(0xFF8B0000);
  static const Color accentBrown = Color(0xFF936D62);
  static const Color link = accentBlueLink;

  // --- Aliases legados (compatibilidade retroativa) ---
  static const Color background = surfaceSoft;
  static const Color card = surfaceCard;

  static const Color statusPago = accentTeal;
  static const Color statusPendente = accentWarning;
  static const Color statusAtrasado = accentDanger;

  static const Color textPrimary = ink;
  static const Color textSecondary = mute;
  static const Color textMuted = stone;
}
