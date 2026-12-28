import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'BeVietnamPro';

  /// Kiểu chữ cho số tiền / số liệu thống kê: đậm, chữ số thẳng cột.
  static TextStyle moneyStyle({double fontSize = 14, Color? color}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData get lightTheme => _build(Brightness.light);

  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final textPrimary = dark ? AppColors.darkTextPrimary : AppColors.ink;
    final textSecondary =
        dark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    final card = dark ? AppColors.darkCard : AppColors.lightSurface;
    final borderColor =
        dark ? Colors.white.withValues(alpha: 0.08) : AppColors.lightBorder;

    TextStyle style(double size, FontWeight weight, double height,
            {Color? color}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: color ?? textPrimary,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBrand,
        brightness: brightness,
        // Nút Material mặc định lấy primary làm nền + onPrimary làm chữ,
        // nên primary là primaryFilled để chữ trắng đạt tương phản AA.
        primary: AppColors.primaryFilled,
        onPrimary: Colors.white,
        primaryContainer:
            dark ? AppColors.primarySoftDark : AppColors.primarySoft,
        onPrimaryContainer: textPrimary,
        secondary: AppColors.accentPink,
        onSecondary: Colors.white,
        surface: surface,
        onSurface: textPrimary,
        error: AppColors.error,
        onError: Colors.white,
      ),
      // Nhiều màn tự đặt nền screenBlue; scaffold mặc định theo token nền
      // sáng #F8FAFC / tối #0A0F1D.
      scaffoldBackgroundColor:
          dark ? AppColors.darkBackground : AppColors.lightBackground,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppColors.buttonRadius),
    );
    final buttonBackground = WidgetStateProperty.resolveWith<Color>(
      (states) => states.contains(WidgetState.disabled)
          ? (dark ? AppColors.disabledBgDark : AppColors.disabledBgLight)
          : AppColors.primaryFilled,
    );
    final buttonForeground = WidgetStateProperty.resolveWith<Color>(
      (states) => states.contains(WidgetState.disabled)
          ? AppColors.disabledText
          : Colors.white,
    );
    final buttonTextStyle = WidgetStatePropertyAll(
      style(15, FontWeight.w600, 1.3, color: Colors.white),
    );
    const buttonMinimumSize = WidgetStatePropertyAll(Size(0, 48));
    const buttonPadding = WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20),
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.inputRadius),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        // h1 — tiêu đề màn
        headlineSmall: style(20, FontWeight.w700, 1.25),
        // h2 — tiêu đề mục
        titleLarge: style(17, FontWeight.w700, 1.3),
        // cardTitle — tiêu đề thẻ
        titleMedium: style(15.5, FontWeight.w600, 1.3),
        titleSmall: style(14, FontWeight.w600, 1.3),
        bodyLarge: style(15, FontWeight.w400, 1.45),
        bodyMedium: style(14, FontWeight.w400, 1.45),
        bodySmall: style(13, FontWeight.w400, 1.4, color: textSecondary),
        labelLarge: style(14, FontWeight.w600, 1.3),
        // caption
        labelMedium: style(12, FontWeight.w500, 1.35, color: textSecondary),
        labelSmall: style(12, FontWeight.w500, 1.35, color: textSecondary),
      ),
      appBarTheme: AppBarTheme(
        // Icon status bar phải tương phản với nền: nền sáng -> icon
        // tối, nền tối -> icon sáng. (SystemUiOverlayStyle.dark là
        // bộ icon TỐI dùng trên nền sáng, .light là icon SÁNG trên
        // nền tối — tên gọi theo màu icon, dễ nhầm ngược.)
        systemOverlayStyle: (dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
        backgroundColor: dark ? AppColors.darkBackground : Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: style(17, FontWeight.w700, 1.3),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: style(14, FontWeight.w400, 1.45, color: textSecondary),
        labelStyle: style(14, FontWeight.w500, 1.4, color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.inputRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: inputBorder(borderColor),
        focusedBorder: inputBorder(AppColors.primaryBrand, 1.5),
        errorBorder: inputBorder(AppColors.error),
        focusedErrorBorder: inputBorder(AppColors.error, 1.5),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: buttonBackground,
          foregroundColor: buttonForeground,
          textStyle: buttonTextStyle,
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: WidgetStatePropertyAll(buttonShape),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: buttonBackground,
          foregroundColor: buttonForeground,
          textStyle: buttonTextStyle,
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: WidgetStatePropertyAll(buttonShape),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: AppColors.primaryFilled,
        checkmarkColor: Colors.white,
        labelStyle: style(13.5, FontWeight.w600, 1.3),
        secondaryLabelStyle:
            style(13.5, FontWeight.w600, 1.3, color: Colors.white),
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.chipRadius),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppColors.sheetTopRadius),
          ),
        ),
      ),
    );
  }
}
