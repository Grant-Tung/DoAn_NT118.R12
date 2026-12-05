import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Loader "hamster chạy trong bánh xe" — vẽ lại bằng Flutter từ mẫu CSS
/// https://uiverse.io/Nawsome/wet-mayfly-23 (Nawsome, 2022): bánh xe xám
/// quay + hamster màu cam chạy bên trong, chu kỳ 1s. Lược giản chi tiết
/// (tai/mắt/đuôi giữ ở mức tối thiểu) nhưng vẫn nhận ra hamster trong
/// bánh xe. Không thêm dependency.
class HamsterWheelLoader extends StatefulWidget {
  const HamsterWheelLoader({super.key, this.size = 120});

  final double size;

  @override
  State<HamsterWheelLoader> createState() => _HamsterWheelLoaderState();
}

class _HamsterWheelLoaderState extends State<HamsterWheelLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: Size(widget.size, widget.size),
        painter: _HamsterWheelPainter(progress: _controller.value),
      ),
    );
  }
}

class _HamsterWheelPainter extends CustomPainter {
  _HamsterWheelPainter({required this.progress});

  /// 0..1 — một vòng chạy = 1s.
  final double progress;

  static const _wheelGrey = Color(0xFF999999);
  static const _hamsterOrange = Color(0xFFF48C25); // hsl(30,90%,55%)
  static const _hamsterCream = Color(0xFFFCE6CF); // hsl(30,90%,90%)
  static const _hamsterPink = Color(0xFFFBB6B6); // hsl(0,90%,85%)

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final u = size.width / 120; // đơn vị tỉ lệ (mẫu CSS dùng em=14px)

    // --- Bánh xe: vành xám + 6 nan quay ngược chiều kim đồng hồ ---
    final ringPaint = Paint()
      ..color = _wheelGrey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * u;
    canvas.drawCircle(center, radius - 3 * u, ringPaint);

    final spokePaint = Paint()
      ..color = _wheelGrey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..strokeCap = StrokeCap.round;
    final spokeAngle = -progress * 2 * math.pi;
    for (var i = 0; i < 6; i++) {
      final a = spokeAngle + i * math.pi / 3;
      canvas.drawLine(
        center,
        center + Offset(math.cos(a), math.sin(a)) * (radius - 6 * u),
        spokePaint,
      );
    }
    canvas.drawCircle(
      center,
      5 * u,
      Paint()..color = _wheelGrey,
    );

    // --- Hamster: nhấp nhô chạy ở nửa dưới bánh xe ---
    // Mẫu CSS: rotate 4° ở đầu/cuối chu kỳ, 0° ở giữa chu kỳ.
    final bobAngle = 4 * math.pow(math.cos(progress * math.pi), 2) *
        math.pi /
        180;
    final bobY = 2 * u * math.sin(progress * 2 * math.pi);
    canvas.save();
    canvas.translate(center.dx, center.dy + 22 * u + bobY);
    canvas.rotate(bobAngle);
    _paintHamster(canvas, u);
    canvas.restore();
  }

  void _paintHamster(Canvas canvas, double u) {
    final orange = Paint()..color = _hamsterOrange;
    final cream = Paint()..color = _hamsterCream;
    final pink = Paint()..color = _hamsterPink;
    final dark = Paint()..color = Colors.black;

    // Đuôi (sau lưng, chếch lên).
    canvas.save();
    canvas.translate(33 * u, -6 * u);
    canvas.rotate(math.pi / 6);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 11 * u, height: 5 * u),
      pink,
    );
    canvas.restore();

    // Thân: bầu dục cam, bụng kem ở dưới.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(2 * u, 0),
        width: 62 * u,
        height: 30 * u,
      ),
      orange,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(2 * u, 7 * u), width: 40 * u, height: 13 * u),
      cream,
    );

    // 4 chân: 2 trước + 2 sau vung ngược pha nhau.
    final legPaint = Paint()
      ..color = _hamsterOrange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * u
      ..strokeCap = StrokeCap.round;
    void leg(double x, double phase) {
      final s = math.sin(progress * 2 * math.pi + phase);
      canvas.drawLine(
        Offset(x, 10 * u),
        Offset(x + 4 * u * s, 21 * u),
        legPaint,
      );
    }

    leg(-16 * u, 0);
    leg(-6 * u, math.pi);
    leg(14 * u, math.pi);
    leg(23 * u, 0);

    // Đầu: tròn cam ở phía trước (trái), tai hồng, mắt đen, mũi hồng.
    canvas.drawCircle(Offset(-28 * u, -12 * u), 13 * u, orange);
    canvas.drawCircle(Offset(-33 * u, -24 * u), 5 * u, pink);
    canvas.drawCircle(Offset(-33 * u, -14 * u), 2.5 * u, dark);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-41 * u, -8 * u),
        width: 5 * u,
        height: 4 * u,
      ),
      pink,
    );
  }

  @override
  bool shouldRepaint(_HamsterWheelPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
