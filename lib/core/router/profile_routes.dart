import 'package:go_router/go_router.dart';
import '../../features/budget/presentation/wallet_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/public_profile_screen.dart';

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
  GoRoute(
    // P2-11: đích của deep link /goroute/u/{id} + ondetour://user/{id}.
    path: '/users/:id',
    name: 'publicProfile',
    builder: (context, state) =>
        PublicProfileScreen(userId: state.pathParameters['id'] ?? ''),
  ),
];
