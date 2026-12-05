import 'package:flutter/material.dart';

/// Design tokens measured from the 15 real screenshots (phone_01..15)
/// and the Play Store / APK images (spec sections 13-14).
class AppColors {
  // Brand
  static const Color primary = Color(0xFF10A3FE); // main blue
  static const Color navy = Color(0xFF0A0F1D); // splash / dark bg
  static const Color accent = Color(0xFFF43F5E); // pink/red: + button, selected chip/tab, Copy button
  static const Color accentSoft = Color(0xFFFFE4E9); // light pink tint

  // Screen backgrounds
  static const Color screenBlue = Color(0xFFEAF3FB); // Feed / Trip / Friends / Chat bg
  static const Color screenWhite = Colors.white; // Explore bg
  static const Color settingsBg = Color(0xFFF5F5F9); // Settings bg (light lavender-grey)
  static const Color skyTop = Color(0xFFDCEEFB); // sky gradient top (Friends empty / Chat)
  static const Color skyBottom = Color(0xFFEAF6FE); // sky gradient bottom

  // Text
  static const Color ink = Color(0xFF111827); // titles, near-black
  static const Color body = Color(0xFF374151); // body text
  static const Color grey = Color(0xFF6B7280); // secondary text
  static const Color muted = Color(0xFF9CA3AF); // inactive icons / hints

  // Ratings
  static const Color starAmber = Color(0xFFF59E0B);

  // Expense category dots (phone_05 budget card)
  static const Color catFood = Color(0xFFEA7C28); // Ăn uống (orange)
  static const Color catTransport = Color(0xFF22A06B); // Di chuyển (green)
  static const Color catActivity = Color(0xFF8B5CF6); // Hoạt động (purple)
  static const Color catOther = Color(0xFF9CA3AF); // Khác (grey)
  static const Color catStay = Color(0xFF3B82F6); // Lưu trú (blue)
  static const Color catShopping = Color(0xFFEC4899); // Mua sắm (pink)

  // Map pins (phone_09)
  static const Color pinFood = Color(0xFFE5484D);
  static const Color pinNature = Color(0xFF22A06B);
  static const Color pinCulture = Color(0xFFF59E0B);

  // Card
  static const double cardRadius = 20;
  static const double chipRadius = 18;

  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get navShadow => const [
        BoxShadow(
          color: Color(0x26000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ];
}
