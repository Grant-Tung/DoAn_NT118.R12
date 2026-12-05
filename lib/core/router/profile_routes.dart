import 'package:go_router/go_router.dart';
import '../../features/budget/presentation/wallet_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';

/// Nhóm route `profile_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildProfileRoutes() => [
  GoRoute(
    path: '/wallet',
    name: 'wallet',
    builder: (context, state) => const WalletScreen(),
  ),
  GoRoute(
    path: '/notifications',
    name: 'notifications',
    builder: (context, state) => const NotificationsScreen(),
  ),
];
