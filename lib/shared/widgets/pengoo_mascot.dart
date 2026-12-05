import 'package:flutter/material.dart';

/// Mascot Pengoo (chim cánh cụt đội nón lá, đeo ba lô cam) vẽ bằng vector
/// theo mô tả mục 13.3 đặc tả — không dùng lại file ảnh của app gốc.
class PengooMascot extends StatelessWidget {
  const PengooMascot({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PengooPainter()),
    );
  }
}

class _PengooPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Ba lô cam phía sau
    final backpackPaint = Paint()..color = const Color(0xFFFF7A2F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.45, w * 0.2, h * 0.34),
        Radius.circular(w * 0.08),
      ),
      backpackPaint,
    );

    // Thân chim cánh cụt
    final bodyPaint = Paint()..color = const Color(0xFF1F2937);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.52, h * 0.6),
        width: w * 0.56,
        height: h * 0.62,
      ),
      bodyPaint,
    );

    // Bụng trắng
    final bellyPaint = Paint()..color = Colors.white;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.53, h * 0.64),
        width: w * 0.38,
        height: h * 0.46,
      ),
      bellyPaint,
    );

    // Mặt trắng
    canvas.drawCircle(Offset(w * 0.52, h * 0.38), w * 0.2, bodyPaint);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.53, h * 0.41),
        width: w * 0.28,
        height: h * 0.22,
      ),
      bellyPaint,
    );

    // Mắt
    final eyePaint = Paint()..color = const Color(0xFF0A0F1D);
    canvas.drawCircle(Offset(w * 0.46, h * 0.38), w * 0.028, eyePaint);
    canvas.drawCircle(Offset(w * 0.60, h * 0.38), w * 0.028, eyePaint);

    // Mỏ vàng cam
    final beakPaint = Paint()..color = const Color(0xFFF59E0B);
    final beak = Path()
      ..moveTo(w * 0.49, h * 0.41)
      ..lineTo(w * 0.57, h * 0.41)
      ..lineTo(w * 0.53, h * 0.46)
      ..close();
    canvas.drawPath(beak, beakPaint);

    // Nón lá vàng rơm
    final hatPaint = Paint()..color = const Color(0xFFFDE047);
    final hat = Path()
      ..moveTo(w * 0.52, h * 0.08)
      ..lineTo(w * 0.24, h * 0.28)
      ..lineTo(w * 0.80, h * 0.28)
      ..close();
    canvas.drawPath(hat, hatPaint);
    final hatBorder = Paint()
      ..color = const Color(0xFFCA8A04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.018;
    canvas.drawPath(hat, hatBorder);

    // Chân cam
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.43, h * 0.90),
        width: w * 0.14,
        height: h * 0.07,
      ),
      beakPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.61, h * 0.90),
        width: w * 0.14,
        height: h * 0.07,
      ),
      beakPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
