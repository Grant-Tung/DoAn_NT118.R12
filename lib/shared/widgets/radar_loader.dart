import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Loader radar — vẽ lại bằng Flutter từ mẫu CSS "Variation of
/// mrhyddenn's loader" của Valeron-T (MIT trên Uiverse):
/// https://uiverse.io/Valeron-T/happy-wolverine-36
/// Vòng tròn tối + 3 vòng đồng tâm mỏng + vệt quét xoay 360° trong 2s
/// + 5 chấm sáng (blip) nhấp nháy trên các vòng. Màu seagreen gốc
/// (#2e8b57) đổi sang màu brand của app ([AppColors.primary]).
/// Không thêm dependency.
class RadarLoader extends StatefulWidget {
  const RadarLoader({
    super.key,
    this.size = 150,
    this.color = AppColors.primary,
  });

  /// Cạnh hình vuông bao ngoài loader (mẫu gốc: 150).
  final double size;

  /// Màu vòng, vệt quét và hào quang của chấm sáng.
  final Color color;

  @override
  State<RadarLoader> createState() => _RadarLoaderState();
}

class _RadarLoaderState extends State<RadarLoader>
    with TickerProviderStateMixin {
  late final AnimationController _sweepController;
  late final AnimationController _blipController;

  @override
  void initState() {
    super.initState();
    // Vệt quét: 1 vòng / 2s, như mẫu CSS (2s linear infinite).
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    // Chấm sáng: nhấp nháy cùng chu kỳ 2s, lệch pha từng chấm.
    _blipController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _sweepController.dispose();
    _blipController.dispose();
    super.dispose();
  }

  /// 5 chấm sáng trên các vòng (góc + tỉ lệ bán kính theo mẫu gốc,
  /// quy về bán kính ngoài 75u): 3 chấm trên vòng giữa (r = 55u),
  /// 1 chấm trên vòng trong (r = 25u), 1 chấm gần vòng ngoài.
  static const _blips = <_RadarBlip>[
    _RadarBlip(angleDeg: 35, radiusFactor: 55 / 75, phase: 0.0),
    _RadarBlip(angleDeg: 115, radiusFactor: 25 / 75, phase: 0.2),
    _RadarBlip(angleDeg: 165, radiusFactor: 55 / 75, phase: 0.4),
    _RadarBlip(angleDeg: 250, radiusFactor: 55 / 75, phase: 0.6),
    _RadarBlip(angleDeg: 320, radiusFactor: 68 / 75, phase: 0.8),
  ];

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final color = widget.color;
    final u = size / 150; // đơn vị tỉ lệ (mẫu CSS dùng khung 150px)
    final radius = size / 2;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          // Nền tối + 3 vòng đồng tâm mỏng.
          CustomPaint(
            size: Size(size, size),
            painter: _RadarRingsPainter(color: color),
          ),
          // Vệt quét: wedge gradient + mép sáng, xoay 360° trong 2s.
          RotationTransition(
            turns: _sweepController,
            child: ClipOval(
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          // Sáng nhất đúng tại mép dẫn đầu (góc 0°,
                          // hướng 3 giờ), mờ dần ngược chiều quét để
                          // vệt sáng kéo dài phía sau mép như radar thật.
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            color.withValues(alpha: 0.18),
                            color.withValues(alpha: 0.55),
                          ],
                          stops: const [0.0, 0.75, 0.9, 1.0],
                        ),
                      ),
                    ),
                    // Mép sáng dẫn đầu vệt quét (border-top 2px mẫu gốc).
                    Positioned(
                      left: radius,
                      top: radius - 1 * u,
                      width: radius,
                      height: 2 * u,
                      child: Container(
                        decoration: BoxDecoration(
                          color: color,
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.8),
                              blurRadius: 8 * u,
                              spreadRadius: 2 * u,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 5 chấm sáng nhấp nháy.
          AnimatedBuilder(
            animation: _blipController,
            builder: (context, _) {
              final t = _blipController.value;
              return Stack(
                children: [
                  for (final blip in _blips)
                    _buildBlip(blip, t, size, u, color),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBlip(
    _RadarBlip blip,
    double t,
    double size,
    double u,
    Color color,
  ) {
    final angle = blip.angleDeg * math.pi / 180;
    final r = size / 2 * blip.radiusFactor;
    final center = Offset(
      size / 2 + r * math.cos(angle),
      size / 2 + r * math.sin(angle),
    );
    // Nhấp nháy: sáng nhanh rồi tắt dần, lệch pha theo từng chấm.
    final phase = (t + blip.phase) % 1.0;
    final pulse = math.sin(phase * math.pi);
    final opacity = 0.15 + 0.85 * pulse * pulse;
    final d = 5 * u; // chấm sáng 5px như mẫu gốc
    return Positioned(
      left: center.dx - d / 2,
      top: center.dy - d / 2,
      child: Opacity(
        opacity: opacity,
        child: Container(
          key: ValueKey('radar-blip-${blip.angleDeg.toInt()}'),
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.9),
                blurRadius: 6 * u,
                spreadRadius: 2 * u,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadarBlip {
  const _RadarBlip({
    required this.angleDeg,
    required this.radiusFactor,
    required this.phase,
  });

  /// Góc vị trí trên vòng (độ, 0° ở hướng 3 giờ).
  final double angleDeg;

  /// Bán kính vị trí / bán kính ngoài của loader.
  final double radiusFactor;

  /// Lệch pha nhấp nháy (0..1 vòng).
  final double phase;
}

class _RadarRingsPainter extends CustomPainter {
  _RadarRingsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final u = size.width / 150;

    // Nền tối của đĩa radar (#212121 như mẫu gốc).
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF212121),
    );

    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, 1.0 * u);

    // Vòng ngoài (viền đĩa) + vòng giữa (inset 20px) + vòng trong (50px).
    canvas.drawCircle(center, radius - ringPaint.strokeWidth / 2, ringPaint);
    canvas.drawCircle(center, radius - 20 * u, ringPaint);
    canvas.drawCircle(center, 25 * u, ringPaint);
  }

  @override
  bool shouldRepaint(_RadarRingsPainter oldDelegate) =>
      color != oldDelegate.color;
}
