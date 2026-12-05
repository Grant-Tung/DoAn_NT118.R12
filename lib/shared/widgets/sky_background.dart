import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Nền trời xanh nhạt kèm mây trắng (tự chuyển sang nền tối khi bật Dark Mode).
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [AppColors.darkBackground, AppColors.darkSurface]
                  : const [AppColors.skyTop, AppColors.skyBottom],
            ),
          ),
        ),
        CustomPaint(painter: _CloudPainter(isDark: isDark)),
        child,
      ],
    );
  }
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.white.withValues(alpha: 0.75);

    void cloud(double cx, double cy, double w, double h) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - w * 0.25, cy + h * 0.15),
          width: w * 0.6,
          height: h * 0.7,
        ),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + w * 0.28, cy + h * 0.12),
          width: w * 0.55,
          height: h * 0.65,
        ),
        paint,
      );
    }

    cloud(size.width * 0.85, size.height * 0.28, size.width * 0.55, 70);
    cloud(size.width * 0.15, size.height * 0.45, size.width * 0.5, 60);
    cloud(size.width * 0.7, size.height * 0.72, size.width * 0.6, 80);
    cloud(size.width * 0.2, size.height * 0.88, size.width * 0.45, 55);
  }

  @override
  bool shouldRepaint(covariant _CloudPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
