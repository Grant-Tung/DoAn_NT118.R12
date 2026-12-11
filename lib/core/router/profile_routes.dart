import 'package:go_router/go_router.dart';
import '../../features/budget/presentation/wallet_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/public_profile_screen.dart';

/// Nhóm route `profile_routes`.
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
    // đích của deep link /u/{id} + travelplanner://user/{id}.
    path: '/users/:id',
    name: 'publicProfile',
    builder: (context, state) =>
        PublicProfileScreen(userId: state.pathParameters['id'] ?? ''),
  ),
];
