import 'package:go_router/go_router.dart';
import '../../features/social_location_share/presentation/social_location_screen.dart';

/// Nhóm route chia sẻ vị trí xã hội (P1-11).
///
/// Deep link vị trí được chia sẻ (hướng 3):
/// `/social-location?lat=..&lng=..` — màn hình hiện thẻ vị trí được chia
/// sẻ thay vì bỏ qua link.
List<RouteBase> buildSocialLocationRoutes() => [
  GoRoute(
    path: '/social-location',
    name: 'socialLocation',
    builder: (context, state) => SocialLocationScreen(
      sharedLat: double.tryParse(state.uri.queryParameters['lat'] ?? ''),
      sharedLng: double.tryParse(state.uri.queryParameters['lng'] ?? ''),
    ),
  ),
];
