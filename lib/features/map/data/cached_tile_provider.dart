import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_map/flutter_map.dart';

/// Cache đĩa dùng chung cho tile bản đồ OSM (D3 — Đợt 4).
///
/// Tile mặc định của flutter_map ([NetworkTileProvider]) chỉ cache trong
/// bộ nhớ của Flutter: tắt/mở lại app hoặc cuộn sang vùng khác là tải lại
/// toàn bộ tile qua mạng. Cache này ghi file tile xuống đĩa (cùng cơ chế
/// [AppImageCache] của ảnh feed — 30 ngày / tối đa 500 file, file cũ
/// nhất bị xóa trước) nên mở lại bản đồ đã xem không gọi mạng nữa.
///
/// [CacheManager] là điểm chích để test (mặc định là cache đĩa thật của
/// app): test truyền một `CacheManager` riêng với `HttpFileService` dùng
/// HTTP client giả đếm request — xem `test/d4_performance_test.dart`.
/// Không truyền gì thì mọi màn bản đồ dùng chung một cache đĩa.
class MapTileCache {
  MapTileCache._();

  static const String cacheKey = 'mapTileCache';

  static final CacheManager instance = CacheManager(
    Config(
      cacheKey,
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 500,
    ),
  );
}

/// Tile provider cho bản đồ OSM có cache đĩa + retry (D3 — Đợt 4).
///
/// Thay cho [NetworkTileProvider] mặc định của [TileLayer]:
///
/// - Lần tải đầu: tải tile qua mạng, ghi file vào cache đĩa
///   ([MapTileCache.instance]); lần sau (kể cả sau khi tắt/mở lại app)
///   đọc file đĩa, không gọi mạng.
/// - Tile lỗi (mất mạng / OSM chặn / 5xx): thử lại tối đa [maxRetries]
///   lần (mặc định 3), mỗi lần chờ lâu hơn lần trước
///   ([retryDelay] × số lần đã thử). Hết lượt thì lỗi được ném ra để
///   flutter_map gọi `errorTileCallback` của [TileLayer] — màn hình hiện
///   banner "Không tải được bản đồ" + nút Thử lại như trước (xem
///   `map_screen.dart`).
///
/// Dùng chung [flutter_cache_manager] với ảnh feed nên không thêm
/// dependency mới (không dùng `flutter_map_cache`).
class CachedTileProvider extends TileProvider {
  CachedTileProvider({
    BaseCacheManager? cacheManager,
    this.maxRetries = 3,
    this.retryDelay = const Duration(milliseconds: 250),
  }) : _cacheManager = cacheManager ?? MapTileCache.instance;

  final BaseCacheManager _cacheManager;

  /// Tổng số lần thử tải 1 tile (lần đầu + thử lại). Mặc định 3.
  final int maxRetries;

  /// Thời gian chờ giữa các lần thử (nhân với số lần đã thử: lần 2 chờ
  /// 1×, lần 3 chờ 2×). Mặc định 250ms.
  final Duration retryDelay;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return _CachedTileImageProvider(
      url: getTileUrl(coordinates, options),
      cacheManager: _cacheManager,
      maxRetries: maxRetries,
      retryDelay: retryDelay,
      headers: headers,
    );
  }
}

/// [ImageProvider] đọc tile qua [BaseCacheManager] + retry.
///
/// Tải bằng `getSingleFile` (cache hit trên đĩa thì không chạm mạng),
/// decode bytes thành [ui.Codec] qua `decode` của Flutter. Lỗi ở lần
/// thử cuối được ném ra để [TileLayer] báo tile lỗi.
class _CachedTileImageProvider
    extends ImageProvider<_CachedTileImageProvider> {
  const _CachedTileImageProvider({
    required this.url,
    required this.cacheManager,
    required this.maxRetries,
    required this.retryDelay,
    required this.headers,
  });

  final String url;
  final BaseCacheManager cacheManager;
  final int maxRetries;
  final Duration retryDelay;
  final Map<String, String> headers;

  @override
  Future<_CachedTileImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture<_CachedTileImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      debugLabel: key.url,
    );
  }

  Future<ui.Codec> _loadAsync(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    Object? lastError;
    StackTrace? lastStack;
    for (var attempt = 0; attempt < key.maxRetries; attempt++) {
      try {
        final file = await key.cacheManager.getSingleFile(
          key.url,
          headers: key.headers,
        );
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) {
          throw StateError('Tile rỗng: ${key.url}');
        }
        return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
      } catch (e, s) {
        lastError = e;
        lastStack = s;
        if (attempt + 1 < key.maxRetries) {
          await Future<void>.delayed(key.retryDelay * (attempt + 1));
        }
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  @override
  bool operator ==(Object other) =>
      other is _CachedTileImageProvider && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
