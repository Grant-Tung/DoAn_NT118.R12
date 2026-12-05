import 'package:flutter/material.dart';

/// Bảng màu OnDetour theo mục 7.1, mục 13–14 đặc tả và bản mẫu UI.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF10A3FE);
  static const Color primaryAlt = Color(0xFF0FA2FD);
  static const Color accentPink = Color(0xFFFF3B6B);
  static const Color accentSoft = Color(0xFFFFE4E9);
  static const Color dangerRed = Color(0xFFEF4444);

  static const Color darkBackground = Color(0xFF0A0F1D);
  static const Color darkSurface = Color(0xFF121A2F);
  static const Color darkCard = Color(0xFF19233D);

  static const Color lightBackground = Color(0xFFFEFEFE);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5EAF2);

  static const Color screenBlue = Color(0xFFEAF3FB);
  static const Color settingsBg = Color(0xFFF5F5F9);
  static const Color skyTop = Color(0xFFDCEEFB);
  static const Color skyBottom = Color(0xFFEAF6FE);

  static const Color onboardingLightBlue = Color(0xFFEFF9FF);
  static const Color onboardingMidBlue = Color(0xFF51BDFD);

  static const Color ink = Color(0xFF111827);
  static const Color body = Color(0xFF374151);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color muted = Color(0xFF9CA3AF);

  static const Color greenPin = Color(0xFF0DBA66);
  static const Color mapboxBlue = Color(0xFF1E8CAB);
  static const Color starAmber = Color(0xFFF59E0B);

  // Expense category dots (Hình 14.5 & 14.14)
  static const Color catFood = Color(0xFFEA7C28);
  static const Color catTransport = Color(0xFF22A06B);
  static const Color catActivity = Color(0xFF8B5CF6);
  static const Color catOther = Color(0xFF9CA3AF);
  static const Color catStay = Color(0xFF3B82F6);
  static const Color catShopping = Color(0xFFEC4899);

  static const double cardRadius = 20;
  static const double chipRadius = 18;

  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> navShadow = [
    BoxShadow(
      color: Color(0x26000000),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  ];

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color screenBg(BuildContext context) =>
      isDark(context) ? darkBackground : screenBlue;

  static Color settingsScreenBg(BuildContext context) =>
      isDark(context) ? darkBackground : settingsBg;

  static Color cardBg(BuildContext context) =>
      isDark(context) ? darkCard : Colors.white;

  static Color surfaceBg(BuildContext context) =>
      isDark(context) ? darkSurface : Colors.white;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? Colors.white : ink;

  static Color textBody(BuildContext context) =>
      isDark(context) ? const Color(0xFFCBD5E1) : body;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? const Color(0xFF94A3B8) : textMuted;

  static Color border(BuildContext context) =>
      isDark(context) ? Colors.white.withValues(alpha: 0.1) : lightBorder;
}
