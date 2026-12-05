import 'package:go_router/go_router.dart';
import '../../features/social_location_share/presentation/social_location_screen.dart';

/// Nhóm route chia sẻ vị trí xã hội (P1-11).
List<RouteBase> buildSocialLocationRoutes() => [
  GoRoute(
    path: '/social-location',
    name: 'socialLocation',
    builder: (context, state) => const SocialLocationScreen(),
  ),
];
