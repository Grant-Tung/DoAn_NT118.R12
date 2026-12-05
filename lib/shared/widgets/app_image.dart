import 'package:flutter/material.dart';

import 'app_images.dart';

/// Widget ảnh dùng chung cho toàn app, thay cho `Image.asset` /
/// `Image.network` trần.
///
/// - Asset local: hiện ảnh thật [fallbackPhoto] trong lúc decode, lỗi thì
///   fallback về ảnh thật đó (không bao giờ để lại ô trống/xám hay ô chữ
///   "placeholder" — ảnh demo phải là ảnh thật rực rỡ).
/// - URL http(s) (vd: ảnh trả về từ API): dùng `Image.network` với
///   `loadingBuilder` + `errorBuilder` fallback về cùng ảnh thật.
/// - `fit` mặc định `BoxFit.cover`; truyền [borderRadius] để bo góc.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = 0,
    this.fallback = AppImages.fallbackPhoto,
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
        // pumpAndSettle timeout; ảnh thật tĩnh vẫn đủ "đang tải".
        if (frame == null) return _loadingPlaceholder();
        return child;
      },
    );
  }

  /// Ảnh mạng: dùng `Image.network` trực tiếp (KHÔNG cache đĩa).
  ///
  /// ĐÃ CÂN NHẮC `cached_network_image` (2026-12-06): bản 3.4.1 tương
  /// thích Flutter 3.50 / Dart 3.13, nhưng CHƯA đổi vì (a) widget test
  /// hiện không mock HTTP — `CachedNetworkImage` sẽ gọi mạng thật trong
  /// test, dễ làm suite treo/flaky; (b) cache đĩa không kiểm chứng được
  /// trên VM (cần build APK + điện thoại). Muốn đổi thì làm sau kèm mock
  /// `HttpClient` cho test (xem `test/live_backend_e2e_test.dart`).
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

  /// Lúc ảnh đang tải/decode: hiện ảnh thật (fallback) thay cho ô xám.
  Widget _loadingPlaceholder() {
    return Image.asset(
      fallback,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      errorBuilder: (_, _, _) => _errorBox(),
    );
  }

  /// Ảnh lỗi: hiện ảnh thật fallback; chỉ khi chính file fallback cũng
  /// lỗi (lỗi đóng gói asset) mới hiện ô báo lỗi cuối cùng.
  Widget _fallbackImage() {
    final fb = fallback == path ? AppImages.hanoiLake : fallback;
    return Image.asset(
      fb,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      errorBuilder: (_, _, _) => _errorBox(),
    );
  }

  /// Ô báo lỗi cuối cùng — chỉ xuất hiện khi asset fallback cũng thiếu,
  /// tức là lỗi build chứ không phải trạng thái demo bình thường.
  Widget _errorBox() {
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
        fallback: AppImages.fallbackPhoto,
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
