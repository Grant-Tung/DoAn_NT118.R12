import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../../core/storage/local_demo_store.dart';
import 'app_image_cache.dart';
import 'app_images.dart';

/// Widget ảnh dùng chung cho toàn app, thay cho `Image.asset` /
/// `Image.network` trần.
///
/// - Asset local: hiện ảnh có sẵn [fallbackPhoto] trong lúc decode, lỗi thì
/// fallback về ảnh có sẵn đó (không bao giờ để lại ô trống/xám hay ô chữ
/// "placeholder" — ảnh demo phải là ảnh có sẵn rực rỡ).
/// - URL http(s) (vd: ảnh trả về từ API): dùng `CachedNetworkImage` với
/// cache đĩa [AppImageCache.instance] — tải lại cùng URL không gọi mạng
/// nữa; lỗi vẫn fallback về ảnh có sẵn như trước.
/// - `fit` mặc định `BoxFit.cover`; truyền [borderRadius] để bo góc.
/// - Ảnh chỉ decode đúng kích thước hiển thị: [memCacheWidth]/
/// [memCacheHeight] (pixel vật lý) giới hạn kích thước decode; không
/// truyền thì tự suy ra từ [width]/[height] × mật độ điểm ảnh của màn
/// hình (tối đa 1200px mỗi chiều). Nhờ đó ảnh gốc 2000px+ hiển thị ở
/// ô 162dp không bị decode full-res gây giật + tốn RAM. Đây chính là
/// bước "thumbnail": decode ở đúng cỡ hiển thị thay vì cỡ gốc;
/// ảnh chờ tải vẫn là ảnh fallback thật như trước (không thêm request
/// thumbnail riêng — server không có endpoint thumbnail).
///
/// [cacheManager] là điểm chích để test (mặc định là cache đĩa thật của
/// app): test truyền một `CacheManager` riêng với `HttpFileService` dùng
/// HTTP client giả đếm số request — xem `test/image_disk_cache_test.dart`.
/// Không truyền gì thì mọi màn dùng chung một cache đĩa.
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
    this.cacheManager,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double borderRadius;
  final String fallback;
  final Alignment alignment;

  /// Cache manager dùng cho ảnh mạng. Null = [AppImageCache.instance].
  final BaseCacheManager? cacheManager;

  /// Giới hạn kích thước decode, tính bằng PIXEL VẬT LÝ (đúng đơn vị
  /// của `CachedNetworkImage.memCacheWidth` / `Image.cacheWidth`).
  /// Null = tự suy ra từ kích thước hiển thị (xem [_resolveMemCache]).
  /// Truyền tường minh khi widget không biết kích thước hiển thị của
  /// chính nó (vd: ảnh trong `Expanded`/`Positioned.fill` không có
  /// [width]/[height]).
  final int? memCacheWidth;
  final int? memCacheHeight;

  /// Giới hạn decode tối đa khi tự suy ra từ kích thước hiển thị:
  /// giữ đủ độ nét cho ảnh feed 4:5 và ảnh hero trên màn hình DPR cao.
  static const int _maxMemCacheDimension = 1600;

  /// Kích thước decode (pixel vật lý) cho ảnh này.
  ///
  /// Lưu ý quan trọng: KHÔNG truyền đồng thời cả cacheWidth lẫn cacheHeight
  /// khi dùng BoxFit.cover vì ResizeImage sẽ nén/kéo ảnh thành hình vuông
  /// hoặc hình chữ nhật dẹt trước khi crop, làm ảnh trên Newsfeed bị mờ.
  /// Chỉ truyền 1 chiều (ưu tiên chiều lớn hơn, tối thiểu 900px cho ảnh rộng)
  /// để Flutter giữ nguyên tỷ lệ gốc sắc nét.
  ({int? width, int? height}) _resolveMemCache(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final screenH = MediaQuery.sizeOf(context).height;

    if (memCacheWidth != null || memCacheHeight != null) {
      return (width: memCacheWidth, height: memCacheHeight);
    }

    // Ưu tiên kích thước khung thật từ constraints; width/height
    // tường minh chỉ là dự phòng khi constraints không hữu hạn.
    double? wPx;
    if (constraints.hasBoundedWidth && constraints.maxWidth > 0) {
      wPx = constraints.maxWidth * dpr;
    } else if (width != null) {
      wPx = width!.isInfinite ? screenW * dpr : width! * dpr;
    }
    double? hPx;
    if (constraints.hasBoundedHeight && constraints.maxHeight > 0) {
      hPx = constraints.maxHeight * dpr;
    } else if (height != null) {
      hPx = height!.isInfinite ? screenH * dpr : height! * dpr;
    }

    if (wPx == null && hPx == null) return (width: null, height: null);

    // Chỉ dùng 1 chiều (chiều lớn hơn) để không làm méo/mờ ảnh BoxFit.cover.
    final target = (wPx ?? 0) >= (hPx ?? 0) ? (wPx ?? hPx!) : hPx!;
    // Ảnh lớn (chiếm ngang màn hình) đảm bảo tối thiểu 1080px để luôn sắc nét.
    final isWide = (width != null && (width!.isInfinite || width! >= 240));
    final minFloor = isWide ? 1080 : 1;
    final clamped = target.round().clamp(minFloor, _maxMemCacheDimension);

    if ((wPx ?? 0) >= (hPx ?? 0)) {
      return (width: clamped, height: null);
    }
    return (width: null, height: clamped);
  }

  bool get _isNetwork =>
      path.startsWith('http://') || path.startsWith('https://');

  /// Ảnh người dùng chọn đã copy vào máy: JSON chỉ giữ đường dẫn tương
  /// đối `user_media/...` (xem LocalDemoStore.saveLocalMedia), hiển thị
  /// thì đổi lại thành file thật trong thư mục tài liệu của app.
  bool get _isLocalMedia => path.startsWith('user_media/');

  bool get _isFilePath =>
      path.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path);

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius > 0
        ? BorderRadius.circular(borderRadius)
        : BorderRadius.zero;
    // Đo kích thước hiển thị thật (kể cả khi width/height để trống
    // hoặc double.infinity trong AspectRatio/Expanded) để decode
    // đúng cỡ khung: decode nhỏ hơn khung là ảnh bị kéo dãn mờ,
    // decode thừa thì giật. BoxFit.cover giữ nguyên tỉ lệ gốc.
    return LayoutBuilder(
      builder: (context, constraints) {
        final memCache = _resolveMemCache(context, constraints);
        final Widget image = _isNetwork
            ? _networkImage(memCache)
            : _isLocalMedia
            ? _localMediaImage(memCache)
            : _isFilePath
            ? _fileImage(File(path), memCache)
            : _assetImage(memCache);
        return ClipRRect(
          borderRadius: radius,
          child: SizedBox(width: width, height: height, child: image),
        );
      },
    );
  }

  Widget _assetImage(({int? width, int? height}) memCache) {
    return Image.asset(
      path,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      // Decode asset đúng cỡ hiển thị (giữ nguyên tỷ lệ gốc).
      cacheWidth: memCache.width,
      cacheHeight: memCache.height,
      errorBuilder: (_, _, _) => _fallbackImage(),
      frameBuilder: (context, child, frame, _) {
        // KHÔNG dùng SkeletonBox (animation lặp vô hạn) ở đây: trong
        // widget test frame ảnh có thể không bao giờ về khiến
        // pumpAndSettle timeout; ảnh có sẵn tĩnh vẫn đủ "đang tải".
        if (frame == null) return _loadingPlaceholder();
        return child;
      },
    );
  }

  Widget _localMediaImage(({int? width, int? height}) memCache) {
    return FutureBuilder<File>(
      future: LocalDemoStore().resolveMedia(path),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) return _loadingPlaceholder();
        return _fileImage(file, memCache);
      },
    );
  }

  Widget _fileImage(File file, ({int? width, int? height}) memCache) {
    return Image.file(
      file,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      cacheWidth: memCache.width,
      cacheHeight: memCache.height,
      errorBuilder: (_, _, _) => _fallbackImage(),
    );
  }

  /// Ảnh mạng: `CachedNetworkImage` với cache đĩa.
  ///
  /// Đổi từ `Image.network` trực tiếp (widget test
  /// không mock HTTP nên `CachedNetworkImage` sẽ gọi mạng thật, dễ treo/
  /// flaky + không kiểm chứng được cache đĩa trên VM). Nay đổi đúng cách:
  /// [cacheManager] là điểm chích để test truyền `CacheManager` riêng với
  /// `HttpFileService` dùng HTTP client giả đếm request — test
  /// `test/image_disk_cache_test.dart` assert lần tải thứ 2 không gọi mạng
  /// nữa (cache hit trên đĩa, đã xóa cả image cache bộ nhớ giữa 2 lần),
  /// ảnh lỗi vẫn hiện placeholder thật, và chạy ổn định 3 lần liên tiếp.
  /// Ảnh trong feed / place detail / avatar đều đi qua [AppImage] nên
  /// tự động được cache đĩa mà không cần sửa từng màn.
  Widget _networkImage(({int? width, int? height}) memCache) {
    return CachedNetworkImage(
      imageUrl: path,
      cacheManager: cacheManager ?? AppImageCache.instance,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      // Decode ảnh mạng giữ nguyên tỷ lệ gốc, sắc nét.
      memCacheWidth: memCache.width,
      memCacheHeight: memCache.height,
      // Giữ hành vi như Image.network cũ: đổi ảnh ngay, không fade 500ms
      // (cũng tránh animation treo pumpAndSettle trong test).
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => _loadingPlaceholder(),
      errorWidget: (_, _, _) => _fallbackImage(),
    );
  }

  /// Lúc ảnh đang tải/decode: hiện ảnh có sẵn (fallback) thay cho ô xám.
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

  /// Ảnh lỗi: hiện ảnh có sẵn fallback; chỉ khi chính file fallback cũng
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

/// Avatar tròn dùng ảnh có sẵn khi có [imagePath], fallback về chữ cái
/// đầu tên trên nền [color] như trước (để các chỗ chưa có ảnh vẫn ổn).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imagePath,
    this.color = const Color(0xFF0EA5E9),
    this.radius = 20,
    this.cacheManager,
  });

  final String name;
  final String? imagePath;
  final Color color;
  final double radius;

  /// Chuyển tiếp xuống [AppImage] (điểm chích để test cache đĩa).
  final BaseCacheManager? cacheManager;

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
        cacheManager: cacheManager,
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
