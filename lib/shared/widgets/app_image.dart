import 'package:flutter/material.dart';

import 'app_images.dart';

/// Widget ảnh dùng chung cho toàn app, thay cho `Image.asset` /
/// `Image.network` trần.
///
/// - Asset local: hiện [SkeletonBox] trong lúc decode, lỗi thì fallback
///   về ảnh placeholder local (không bao giờ để lại ô trống/xám).
/// - URL http(s) (vd: ảnh trả về từ API): dùng `Image.network` với
///   `loadingBuilder` + `errorBuilder` fallback về cùng placeholder.
/// - `fit` mặc định `BoxFit.cover`; truyền [borderRadius] để bo góc.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = 0,
    this.fallback = AppImages.placeholderLake,
    this.alignment = Alignment.center,
  });

  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double borderRadius;
  final String fallback;
  final Alignment alignment;

  bool get _isNetwork =>
      path.startsWith('http://') || path.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius > 0
        ? BorderRadius.circular(borderRadius)
        : BorderRadius.zero;
    final Widget image = _isNetwork ? _networkImage() : _assetImage();
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(width: width, height: height, child: image),
    );
  }

  Widget _assetImage() {
    return Image.asset(
      path,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      errorBuilder: (_, _, _) => _fallbackImage(),
      frameBuilder: (context, child, frame, _) {
        // KHÔNG dùng SkeletonBox (animation lặp vô hạn) ở đây: trong
        // widget test frame ảnh có thể không bao giờ về khiến
        // pumpAndSettle timeout; placeholder tĩnh vẫn đủ "đang tải".
        if (frame == null) return _loadingPlaceholder();
        return child;
      },
    );
  }

  Widget _networkImage() {
    return Image.network(
      path,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _loadingPlaceholder();
      },
      errorBuilder: (_, _, _) => _fallbackImage(),
    );
  }

  /// Ô xám tĩnh trong lúc ảnh đang tải (không animation lặp).
  Widget _loadingPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFE5E7EB),
      child: const Icon(
        Icons.image_outlined,
        color: Color(0xFF9CA3AF),
        size: 32,
      ),
    );
  }

  Widget _fallbackImage() {
    if (fallback == path) {
      return Container(
        width: width,
        height: height,
        color: const Color(0xFFE5E7EB),
        child: const Icon(
          Icons.image_outlined,
          color: Color(0xFF9CA3AF),
          size: 32,
        ),
      );
    }
    return Image.asset(
      fallback,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        color: const Color(0xFFE5E7EB),
        child: const Icon(
          Icons.image_outlined,
          color: Color(0xFF9CA3AF),
          size: 32,
        ),
      ),
    );
  }
}

/// Avatar tròn dùng ảnh thật khi có [imagePath], fallback về chữ cái
/// đầu tên trên nền [color] như trước (để các chỗ chưa có ảnh vẫn ổn).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imagePath,
    this.color = const Color(0xFF0EA5E9),
    this.radius = 20,
  });

  final String name;
  final String? imagePath;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    if (imagePath == null || imagePath!.isEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: color,
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: radius * 0.85,
          ),
        ),
      );
    }
    return ClipOval(
      child: AppImage(
        path: imagePath!,
        width: radius * 2,
        height: radius * 2,
        fallback: AppImages.placeholderLake,
      ),
    );
  }
}

/// Lớp phủ gradient đen từ dưới lên, dùng trên ảnh hero để chữ trắng
/// đè lên vẫn đọc được.
class HeroGradient extends StatelessWidget {
  const HeroGradient({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xB3000000)],
        ),
      ),
    );
  }
}
