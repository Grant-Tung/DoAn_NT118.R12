import 'package:flutter/material.dart';

/// Mascot Grunt — mèo trắng đen mặt tròn, linh vật của TravelPlanner.
///
/// Hiển thị ảnh `assets/images/grunt_mascot.png` cắt tròn; dùng làm
/// avatar chat trợ lý, splash và các trạng thái trống. API giữ nguyên
/// như mascot cũ: chỉ cần truyền [size] (cạnh của hình vuông chứa).
class GruntMascot extends StatelessWidget {
  const GruntMascot({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Image.asset(
          'assets/images/grunt_mascot.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          semanticLabel: 'Grunt',
        ),
      ),
    );
  }
}
