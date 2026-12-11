import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/chat/presentation/chat_inbox_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/feed/presentation/feed_screen.dart';
import '../../features/feed/presentation/post_detail_screen.dart';
import '../../features/map/presentation/map_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../deeplink/deep_link_parser.dart';
import 'admin_routes.dart';
import 'booking_routes.dart';
import 'chat_routes.dart';
import 'app_update_routes.dart';
import 'contribution_routes.dart';
import 'core_routes.dart';
import 'discovery_routes.dart';
import 'events_routes.dart';
import 'itinerary_export_routes.dart';
import 'lookback_routes.dart';
import 'marketplace_routes.dart';
import 'moderation_routes.dart';
import 'partner_routes.dart';
import 'passport_routes.dart';
import 'photo_viewer_routes.dart';
import 'profile_routes.dart';
import 'quest_routes.dart';
import 'settlement_routes.dart';
import 'saved_items_routes.dart';
import 'search_routes.dart';
import 'shell_scaffold.dart';
import 'social_location_routes.dart';
import 'stars_routes.dart';
import 'subscription_routes.dart';
import 'travel_book_routes.dart';
import 'trip_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    // deep link mở app lạnh đi qua initial route của hệ thống nên
    // GoRouter nhận thẳng location dạng `travelplanner://trip/...` (không phải
    // path nội bộ) rồi báo "no routes for location". Chuẩn hóa ở redirect
    // — trước khi match route — về path nội bộ qua cùng parser mà
    // DeepLinkService dùng. Location `/` (nút "Go to home page" mặc định
    // của GoRouter) cũng không có route nào nên đưa về `/home` hợp lệ.
    redirect: (context, state) {
      final uri = state.uri;
      if (uri.scheme == 'travelplanner' ||
          (uri.scheme == 'https' && uri.host == 'travelplanner.app')) {
        return parseDeepLinkToRoute(uri);
      }
      if (uri.path == '/' && uri.scheme.isEmpty) return '/home';
      return null;
    },
    // trang lỗi mặc định của GoRouter có nút "Go to home page"
    // đi về `/` (không tồn tại) và tràn `BOTTOM OVERFLOWED BY 25 PIXELS`
    // trên màn hẹp. Trang lỗi riêng: cuộn được + nút về `/home` hợp lệ.
    errorBuilder: (context, state) =>
        AppErrorScreen(error: state.error.toString()),
    routes: [
      ...buildCoreRoutes(),
      ...buildDiscoveryRoutes(),
      ...buildEventsRoutes(),
      ...buildItineraryExportRoutes(),
      ...buildTripRoutes(),
      ...buildQuestRoutes(),
      ...buildChatRoutes(),
      ...buildMarketplaceRoutes(),
      ...buildBookingRoutes(),
      ...buildProfileRoutes(),
      ...buildTravelBookRoutes(),
      ...buildLookbackRoutes(),
      ...buildContributionRoutes(),
      ...buildPartnerRoutes(),
      ...buildPassportRoutes(),
      ...buildSubscriptionRoutes(),
      ...buildModerationRoutes(),
      ...buildAppUpdateRoutes(),
      ...buildSettlementRoutes(),
      ...buildSocialLocationRoutes(),
      ...buildStarsRoutes(),
      ...buildSearchRoutes(),
      ...buildSavedItemsRoutes(),
      ...buildPhotoViewerRoutes(),
      ...buildAdminRoutes(),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ShellScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (context, state) => const FeedScreen(),
                routes: [
                  GoRoute(
                    path: 'post/:id',
                    name: 'postDetail',
                    builder: (context, state) => PostDetailScreen(
                      postId: state.pathParameters['id'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                name: 'map',
                // Chỉ đường từ chi tiết quán: /map?lat=..&lng=..&label=..
                // focus bản đồ vào tọa độ quán; không có query thì
                // MapScreen chạy như cũ theo thành phố đang chọn.
                builder: (context, state) => MapScreen(
                  focusLat: double.tryParse(
                    state.uri.queryParameters['lat'] ?? '',
                  ),
                  focusLng: double.tryParse(
                    state.uri.queryParameters['lng'] ?? '',
                  ),
                  focusLabel: state.uri.queryParameters['label'],
                ),
                routes: [
                  GoRoute(
                    path: 'explore',
                    name: 'explore',
                    builder: (context, state) => const ExploreScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chat',
                name: 'chat',
                builder: (context, state) => const ChatInboxScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'settings',
                    name: 'settings',
                    builder: (context, state) => const SettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Trang lỗi route: thay trang mặc định của GoRouter.
///
/// - Nút về `/home` (route hợp lệ) thay vì `/` (không có route nào).
/// - Nội dung cuộn được (`SingleChildScrollView`) để không tràn
/// `BOTTOM OVERFLOWED BY 25 PIXELS` trên màn hẹp như trang mặc định.
class AppErrorScreen extends StatelessWidget {
  const AppErrorScreen({super.key, this.error = ''});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TravelPlanner')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.error_outline, size: 56, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Không tìm thấy trang',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Liên kết này đã hết hạn hoặc không còn tồn tại.',
              textAlign: TextAlign.center,
            ),
            if (error.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.go('/home'),
              child: const Text('Về trang chủ'),
            ),
          ],
        ),
      ),
    );
  }
}
