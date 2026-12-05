import 'package:go_router/go_router.dart';
import '../../features/contribution/presentation/contribution_screen.dart';

/// Nhóm route đóng góp địa điểm + đề xuất sửa (P1-7).
/// `?tab=1` mở thẳng tab "Của tôi" (dùng cho mục "Đóng góp của tôi"
/// trong Cài đặt).
List<RouteBase> buildContributionRoutes() => [
  GoRoute(
    path: '/contributions',
    name: 'contributions',
    builder: (context, state) => ContributionScreen(
      initialTab:
          int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0,
    ),
  ),
];
