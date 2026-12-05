import 'package:go_router/go_router.dart';

import '../../shared/widgets/photo_viewer.dart';

/// Route trình xem ảnh toàn màn hình `/photos` — nhận tham số qua
/// `state.extra` ([PhotoViewerArgs]), mở bằng `openPhotoViewer(context, args)`.
List<RouteBase> buildPhotoViewerRoutes() => [
  GoRoute(
    path: '/photos',
    name: 'photoViewer',
    builder: (context, state) {
      final args = state.extra as PhotoViewerArgs?;
      return PhotoViewerScreen(args: args);
    },
  ),
];
