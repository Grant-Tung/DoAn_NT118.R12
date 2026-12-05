import 'package:flutter/material.dart';

/// Simplified original Pengoo penguin (NOT the APK's 3D render):
/// round black/white penguin body, orange beak + feet, conical straw hat,
/// orange backpack strap. Used on splash, chat avatar, friends empty state.
class PengooAvatar extends StatelessWidget {
  const PengooAvatar({super.key, this.size = 96});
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
    final cx = w / 2;

    // Backpack (orange, behind body)
    final packPaint = Paint()..color = const Color(0xFFE8590C);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx - w * 0.30, h * 0.58), width: w * 0.30, height: h * 0.42),
        const Radius.circular(10),
      ),
      packPaint,
    );

    // Body (black oval)
    final bodyPaint = Paint()..color = const Color(0xFF20242B);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.58), width: w * 0.78, height: h * 0.80), bodyPaint);

    // Belly (white oval)
    final bellyPaint = Paint()..color = Colors.white;
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.64), width: w * 0.52, height: h * 0.56), bellyPaint);

    // Feet (orange)
    final feetPaint = Paint()..color = const Color(0xFFFFB020);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.20, h * 0.96), width: w * 0.22, height: h * 0.10), feetPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.20, h * 0.96), width: w * 0.22, height: h * 0.10), feetPaint);

    // Eyes (happy closed arcs)
    final eyePaint = Paint()
      ..color = const Color(0xFF20242B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCenter(center: Offset(cx - w * 0.14, h * 0.40), width: w * 0.12, height: h * 0.09), 3.5, 2.4, false, eyePaint);
    canvas.drawArc(Rect.fromCenter(center: Offset(cx + w * 0.14, h * 0.40), width: w * 0.12, height: h * 0.09), 3.5, 2.4, false, eyePaint);

    // Beak (orange)
    final beakPaint = Paint()..color = const Color(0xFFFFB020);
    final beak = Path()
      ..moveTo(cx - w * 0.06, h * 0.46)
      ..lineTo(cx + w * 0.06, h * 0.46)
      ..lineTo(cx, h * 0.54)
      ..close();
    canvas.drawPath(beak, beakPaint);

    // Cheeks (pink)
    final cheekPaint = Paint()..color = const Color(0xFFFFB3C1);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.24, h * 0.50), width: w * 0.10, height: h * 0.06), cheekPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.24, h * 0.50), width: w * 0.10, height: h * 0.06), cheekPaint);

    // Conical straw hat
    final hatPaint = Paint()..color = const Color(0xFFF2D8A0);
    final hat = Path()
      ..moveTo(cx - w * 0.42, h * 0.30)
      ..quadraticBezierTo(cx, h * 0.02, cx + w * 0.42, h * 0.30)
      ..quadraticBezierTo(cx, h * 0.36, cx - w * 0.42, h * 0.30)
      ..close();
    canvas.drawPath(hat, hatPaint);
    // Hat band
    final bandPaint = Paint()..color = const Color(0xFFD9A441);
    canvas.drawPath(
      Path()
        ..moveTo(cx - w * 0.34, h * 0.27)
        ..quadraticBezierTo(cx, h * 0.315, cx + w * 0.34, h * 0.27)
        ..lineTo(cx + w * 0.30, h * 0.315)
        ..quadraticBezierTo(cx, h * 0.35, cx - w * 0.30, h * 0.315)
        ..close(),
      bandPaint,
    );
    // Waving flipper (right)
    final flipPaint = Paint()..color = const Color(0xFF20242B);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.44, h * 0.52), width: w * 0.12, height: h * 0.26), flipPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
