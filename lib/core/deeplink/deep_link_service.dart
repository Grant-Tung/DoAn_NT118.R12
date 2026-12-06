import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import 'deep_link_parser.dart';

/// Lắng nghe deep link mở app + link/text được share từ app khác (P2-11),
/// rồi điều hướng bằng GoRouter.
///
/// - Mở app bằng link: `AppLinks.getInitialLink` + `uriLinkStream`.
/// - Share intent (`ACTION_SEND` text/plain): `ReceiveSharingIntent`
///   (initial + stream); chỉ xử lý khi text chứa link OnDetour.
/// - Link không nhận diện được thì bỏ qua, không crash, không điều hướng.
///
/// `attach` chỉ gắn 1 lần (guard `_attached`); app gọi nó 1 lần sau
/// frame đầu từ `_OnDetourAppState.initState` (D4 — không gọi trong
/// `build` nữa để đường vẽ frame đầu nhẹ nhất).
class DeepLinkService {
  bool _attached = false;
  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  void attach(GoRouter router) {
    if (_attached) return;
    _attached = true;

    final appLinks = AppLinks();
    unawaited(_handleInitialLink(appLinks, router));
    _linkSub = appLinks.uriLinkStream.listen(
      (uri) {
        final route = parseDeepLinkToRoute(uri);
        if (route != null) router.go(route);
      },
      onError: (_) {},
    );

    unawaited(_handleInitialMedia(router));
    _mediaSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (files) => _handleSharedFiles(files, router),
      onError: (_) {},
    );
  }

  /// Hủy lắng nghe (gọi khi app dispose service). Nếu không gọi thì các
  /// subscription sống cùng vòng đời app — đúng ý đồ hiện tại.
  Future<void> dispose() async {
    await _linkSub?.cancel();
    await _mediaSub?.cancel();
    _linkSub = null;
    _mediaSub = null;
    _attached = false;
  }

  Future<void> _handleInitialLink(AppLinks appLinks, GoRouter router) async {
    try {
      final uri = await appLinks.getInitialLink();
      final route = uri == null ? null : parseDeepLinkToRoute(uri);
      if (route != null) router.go(route);
    } catch (_) {
      // Không có link mở app hoặc platform chưa sẵn sàng — bỏ qua.
    }
  }

  Future<void> _handleInitialMedia(GoRouter router) async {
    try {
      final files = await ReceiveSharingIntent.instance.getInitialMedia();
      _handleSharedFiles(files, router);
    } catch (_) {
      // Không có nội dung share hoặc platform chưa sẵn sàng — bỏ qua.
    }
  }

  void _handleSharedFiles(List<SharedMediaFile> files, GoRouter router) {
    for (final file in files) {
      if (file.type != SharedMediaType.text &&
          file.type != SharedMediaType.url) {
        continue;
      }
      final route = extractDeepLinkRoute(file.path);
      if (route != null) {
        router.go(route);
        return;
      }
    }
  }
}

final deepLinkServiceProvider = Provider<DeepLinkService>(
  (_) => DeepLinkService(),
);
