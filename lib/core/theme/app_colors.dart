import 'package:flutter/material.dart';

/// Bảng màu và design token TravelPlanner.
///
/// Quy ước tương phản (WCAG AA):
/// - [primaryFilled] dùng làm nền nút chính / chip đang chọn có chữ trắng.
/// - [primaryBrand] (và [primary] giữ tương thích cũ) dùng cho icon active,
///   viền focus, badge nhẹ và gradient — không dùng làm nền dưới chữ trắng
///   vì tương phản chưa đạt AA.
/// - [muted] chỉ dùng cho icon / trạng thái disabled, tuyệt đối không dùng
///   cho chữ nội dung; chữ phụ dùng [textMuted] (sáng) / [darkTextSecondary]
///   (tối).
class AppColors {
  const AppColors._();

  // --- Màu thương hiệu ---
  /// Màu brand gốc, giữ nguyên giá trị để không vỡ các chỗ dùng cũ.
  /// Nền nút/chữ trắng phải dùng [primaryFilled] thay vì màu này.
  static const Color primary = Color(0xFF10A3FE);
  static const Color primaryBrand = Color(0xFF10A3FE);
  static const Color primaryAlt = Color(0xFF0FA2FD);

  /// Nền nút chính, chip đang chọn (chữ trắng đạt tương phản AA).
  static const Color primaryFilled = Color(0xFF0284C7);

  /// Nền chip phụ / badge ở chế độ sáng và tối.
  static const Color primarySoft = Color(0xFFE0F2FE);
  static const Color primarySoftDark = Color(0xFF0C2D48);

  static const Color accentPink = Color(0xFFE11D48);
  static const Color accentSoft = Color(0xFFFFE4E9);
  static const Color dangerRed = Color(0xFFEF4444);

  // --- Màu trạng thái (màu chữ/icon + nền mềm đi kèm) ---
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorSoft = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0369A1);
  static const Color infoSoft = Color(0xFFE0F2FE);

  // --- Chế độ tối ---
  static const Color darkBackground = Color(0xFF0A0F1D);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkCard = Color(0xFF182235);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // --- Chế độ sáng ---
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5EAF2);

  static const Color screenBlue = Color(0xFFEAF3FB);
  static const Color settingsBg = Color(0xFFF5F5F9);
  static const Color skyTop = Color(0xFFDCEEFB);
  static const Color skyBottom = Color(0xFFEAF6FE);

  static const Color onboardingLightBlue = Color(0xFFEFF9FF);
  static const Color onboardingMidBlue = Color(0xFF51BDFD);

  // --- Chữ ---
  static const Color ink = Color(0xFF111827);
  static const Color body = Color(0xFF374151);

  /// Chữ phụ ở chế độ sáng (đạt AA trên nền sáng).
  static const Color textMuted = Color(0xFF5B6472);

  /// Chỉ dùng cho icon / disabled — không dùng cho chữ nội dung.
  static const Color muted = Color(0xFF9CA3AF);

  // --- Nút disabled ---
  static const Color disabledBgLight = Color(0xFFE2E8F0);
  static const Color disabledBgDark = Color(0xFF1E293B);
  static const Color disabledText = Color(0xFF94A3B8);

  static const Color greenPin = Color(0xFF0DBA66);
  static const Color mapboxBlue = Color(0xFF1E8CAB);
  static const Color starAmber = Color(0xFFF59E0B);

  // Expense category dots
  static const Color catFood = Color(0xFFEA7C28);
  static const Color catTransport = Color(0xFF22A06B);
  static const Color catActivity = Color(0xFF8B5CF6);
  static const Color catOther = Color(0xFF9CA3AF);
  static const Color catStay = Color(0xFF3B82F6);
  static const Color catShopping = Color(0xFFEC4899);

  // --- Bo góc ---
  static const double cardRadius = 16;
  static const double imageRadius = 12;
  static const double inputRadius = 12;
  static const double buttonRadius = 12;
  static const double chipRadius = 999;
  static const double sheetTopRadius = 24;

  // --- Khoảng cách ---
  static const double space4 = 4;
  static const double space8 = 8;
  static const double space16 = 16;
  static const double space24 = 24;

  /// Lề ngang chuẩn của màn hình.
  static const double screenPadding = 16;

  /// Đệm đáy cho các màn trong Shell để nội dung không bị thanh điều hướng
  /// nổi che (cộng thêm `MediaQuery.paddingOf(context).bottom` khi dùng).
  static const double shellBottomPadding = 104;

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

  /// Nền chip phụ / badge theo chế độ sáng/tối.
  static Color primarySoftBg(BuildContext context) =>
      isDark(context) ? primarySoftDark : primarySoft;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : ink;

  static Color textBody(BuildContext context) =>
      isDark(context) ? const Color(0xFFCBD5E1) : body;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textMuted;

  static Color border(BuildContext context) =>
      isDark(context) ? Colors.white.withValues(alpha: 0.08) : lightBorder;
}
