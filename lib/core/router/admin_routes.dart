import 'package:go_router/go_router.dart';

import '../../features/admin_places/presentation/admin_place_edit_screen.dart';
import '../../features/admin_places/presentation/admin_places_screen.dart';
import '../../features/explore/data/explore_models.dart';

/// Route quản trị địa điểm (admin demo — chỉ sửa mô tả + ảnh).
///
/// ĐĂNG KÝ (parent áp dụng — KHÔNG tự sửa app_router):
///   1. Thêm import vào `lib/core/router/app_router.dart`:
///        `import 'admin_routes.dart';`
///   2. Thêm vào danh sách `routes` (cùng nhóm với các
///      `...buildXxxRoutes()` khác, trước `StatefulShellRoute`):
///        `...buildAdminRoutes(),`
List<RouteBase> buildAdminRoutes() => [
  GoRoute(
    path: '/admin/places',
    name: 'admin-places',
    builder: (context, state) => const AdminPlacesScreen(),
    routes: [
      GoRoute(
        path: ':placeId',
        name: 'admin-place-edit',
        builder: (context, state) {
          // Màn sửa nhận PlaceSummary qua extra (đã có sẵn từ danh sách
          // tìm kiếm); vào thẳng bằng deep link mà không có extra thì
          // về lại danh sách thay vì crash.
          final place = state.extra as PlaceSummary?;
          if (place == null) return const AdminPlacesScreen();
          return AdminPlaceEditScreen(place: place);
        },
      ),
    ],
  ),
];
