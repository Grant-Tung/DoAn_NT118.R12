import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/chat/presentation/chat_inbox_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/feed/presentation/feed_screen.dart';
import '../../features/feed/presentation/post_detail_screen.dart';
import '../../features/map/presentation/map_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import 'chat_routes.dart';
import 'app_update_routes.dart';
import 'contribution_routes.dart';
import 'core_routes.dart';
import 'discovery_routes.dart';
import 'events_routes.dart';
import 'itinerary_export_routes.dart';
import 'marketplace_routes.dart';
import 'moderation_routes.dart';
import 'partner_routes.dart';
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
    routes: [
      ...buildCoreRoutes(),
      ...buildDiscoveryRoutes(),
      ...buildEventsRoutes(),
      ...buildItineraryExportRoutes(),
      ...buildTripRoutes(),
      ...buildQuestRoutes(),
      ...buildChatRoutes(),
      ...buildMarketplaceRoutes(),
      ...buildProfileRoutes(),
      ...buildTravelBookRoutes(),
      ...buildContributionRoutes(),
      ...buildPartnerRoutes(),
      ...buildSubscriptionRoutes(),
      ...buildModerationRoutes(),
      ...buildAppUpdateRoutes(),
      ...buildSettlementRoutes(),
      ...buildSocialLocationRoutes(),
      ...buildStarsRoutes(),
      ...buildSearchRoutes(),
      ...buildSavedItemsRoutes(),
      ...buildPhotoViewerRoutes(),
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
                builder: (context, state) => const MapScreen(),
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
