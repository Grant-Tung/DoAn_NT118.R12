import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import 'app_image.dart';
import 'app_toast.dart';

/// Tham số mở trình xem ảnh toàn màn hình (đi qua `state.extra` của
/// route `/photos` — xem `lib/core/router/photo_viewer_routes.dart`).
class PhotoViewerArgs {
  const PhotoViewerArgs({
    required this.images,
    this.initialIndex = 0,
    this.title,
    this.subtitle,
    this.placeName,
    this.placeAddress,
    this.placeRating,
    this.placeReviewCount,
    this.placeThumb,
    this.placeId,
  });

  /// Danh sách ảnh (asset local hoặc URL http). Bắt buộc có ít nhất 1.
  final List<String> images;
  final int initialIndex;

  /// Dòng tác giả ở thanh trên (vd: tên người đăng + ngày đăng).
  final String? title;
  final String? subtitle;

  /// Thẻ địa điểm ở đáy (như ảnh mẫu user gửi). Có [placeId] thì chạm
  /// vào thẻ sẽ đóng viewer và mở chi tiết địa điểm đó.
  final String? placeName;
  final String? placeAddress;
  final double? placeRating;
  final int? placeReviewCount;
  final String? placeThumb;
  final String? placeId;
}

/// Mở trình xem ảnh toàn màn hình.
void openPhotoViewer(BuildContext context, PhotoViewerArgs args) {
  context.push('/photos', extra: args);
}

/// Trình xem ảnh toàn màn hình: lướt ngang qua toàn bộ ảnh (PageView),
/// pinch-zoom từng ảnh (InteractiveViewer), hiển thị "1 / N", nút X đóng,
/// nút chia sẻ/lưu (share sheet hệ thống), thẻ địa điểm ở đáy khi có.
///
/// Khi chưa zoom thì vuốt ngang đổi ảnh; khi đã zoom thì khóa vuốt ngang
/// để kéo/zoom ảnh, bấm đúp hoặc thu nhỏ về 1x để vuốt tiếp.
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({super.key, required this.args});

  final PhotoViewerArgs? args;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageController;
  late final TransformationController _zoomController;
  late int _index;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    final args = widget.args;
    _index = args == null || args.images.isEmpty
        ? 0
        : args.initialIndex.clamp(0, args.images.length - 1);
    _pageController = PageController(initialPage: _index);
    _zoomController = TransformationController()..addListener(_onZoomChanged);
  }

  void _onZoomChanged() {
    final zoomed = _zoomController.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _isZoomed) setState(() => _isZoomed = zoomed);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _zoomController.dispose();
    super.dispose();
  }

  Future<Uint8List> _loadBytes(String path) async {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final client = HttpClient();
      try {
        final request = await client.getUrl(Uri.parse(path));
        final response = await request.close();
        return await consolidateHttpClientResponseBytes(response);
      } finally {
        client.close();
      }
    }
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List();
  }

  Future<void> _shareCurrent() async {
    final args = widget.args;
    if (args == null || args.images.isEmpty) return;
    try {
      final bytes = await _loadBytes(args.images[_index]);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'vietdetour_photo_${_index + 1}.jpg',
              mimeType: 'image/jpeg',
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) showTopAppToast(context, 'Không chia sẻ được ảnh này');
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    if (args == null || args.images.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.close),
            // Dùng Navigator thay cho context.pop() để màn này vẫn đóng
            // được khi được mở ngoài GoRouter (vd: trong widget test).
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: const Center(
          child: Text(
            'Không có ảnh để xem',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            // Khóa vuốt ngang khi đang zoom để kéo/zoom ảnh.
            physics: _isZoomed
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            itemCount: args.images.length,
            onPageChanged: (i) {
              _zoomController.value = Matrix4.identity();
              setState(() => _index = i);
            },
            itemBuilder: (context, i) {
              return InteractiveViewer(
                transformationController: _zoomController,
                minScale: 1.0,
                maxScale: 4.0,
                // Chỉ cho kéo ảnh khi đã zoom; chưa zoom thì vuốt ngang
                // thuộc về PageView (đổi ảnh).
                panEnabled: _isZoomed,
                scaleEnabled: true,
                child: Center(
                  child: AppImage(
                    path: args.images[i],
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              );
            },
          ),
          // Thanh trên: X | tác giả | "1 / N" | chia sẻ.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.close,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    if (args.title != null) ...[
                      const SizedBox(width: 12),
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          args.title!.trim().isEmpty
                              ? '?'
                              : args.title!.trim()[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              args.title!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            if (args.subtitle != null)
                              Text(
                                args.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else
                      const Spacer(),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_index + 1} / ${args.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RoundButton(
                      icon: Icons.share_outlined,
                      onTap: _shareCurrent,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Thẻ địa điểm ở đáy (như ảnh mẫu): chạm để mở chi tiết
          // địa điểm (khi có placeId), không thì chỉ hiển thị.
          if (args.placeName != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: GestureDetector(
                  onTap: args.placeId == null
                      ? null
                      : () {
                          final id = args.placeId!;
                          Navigator.of(context).maybePop();
                          context.push('/place/$id');
                        },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: AppImage(
                            path: args.placeThumb ?? args.images[_index],
                            width: 56,
                            height: 56,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.eco_outlined,
                                    size: 15,
                                    color: Colors.white70,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      args.placeName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (args.placeAddress != null)
                                Text(
                                  args.placeAddress!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                              if (args.placeRating != null)
                                Text(
                                  '${args.placeRating} ★'
                                  '${args.placeReviewCount != null ? ' (${args.placeReviewCount})' : ''}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}
