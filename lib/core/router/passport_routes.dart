import 'package:go_router/go_router.dart';

import '../../features/passport/presentation/passport_screen.dart';

/// Route Hộ chiếu `/passport` — theo mẫu `photo_viewer_routes.dart`.
///
/// ĐĂNG KÝ (parent áp dụng — KHÔNG tự sửa app_router):
///   1. Thêm import vào `lib/core/router/app_router.dart`:
///        `import 'passport_routes.dart';`
///   2. Thêm vào danh sách `routes` (cùng nhóm với các
///      `...buildXxxRoutes()` khác, trước `StatefulShellRoute`):
///        `...buildPassportRoutes(),`
List<RouteBase> buildPassportRoutes() => [
  GoRoute(
    path: '/passport',
    name: 'passport',
    builder: (context, state) => const PassportScreen(),
  ),
];
