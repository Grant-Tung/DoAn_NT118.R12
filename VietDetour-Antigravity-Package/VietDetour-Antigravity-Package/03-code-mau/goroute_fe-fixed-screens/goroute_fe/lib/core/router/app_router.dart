import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/legal_consent_screen.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/feed/feed_screen.dart';
import '../../features/feed/post_detail_screen.dart';
import '../../features/trip/trip_detail_screen.dart';
import '../../features/home/home_map_screen.dart';
import '../../features/explore/explore_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/create/add_expense_screen.dart';
import '../../features/create/create_itinerary_screen.dart';
import '../../features/create/checkin_screen.dart';
import '../../features/create/join_trip_screen.dart';
import '../../features/create/camera_screen.dart';
import '../../features/places/place_detail_screen.dart';
import '../../features/trip/my_trip_detail_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../shared/widgets/app_bottom_nav.dart';
import '../../shared/widgets/plus_menu.dart';

/// App router (go_router).
///
/// Navigation model decided from the real screenshots ("Đã tự quyết",
/// see PLAN.md):
/// - Home branch = Feed (top tabs "Dành cho bạn" | "Bạn bè") -> post detail -> trip detail.
/// - Map branch = Map (phone_09) <-> Explore (phone_10).
/// - Chat branch = Chat list (phone_11).
/// - Profile branch = Profile (Play 13.3) -> Settings (phone_12).
/// - The center + button is an ACTION (not a tab): it opens the 4-option
///   create menu (Check-in / Thêm chi tiêu / Tham gia chuyến đi / Tạo lịch trình).
final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    GoRoute(path: '/legal', builder: (_, __) => const LegalConsentScreen()),
    GoRoute(path: '/auth', builder: (_, __) => const AuthScreen()),
    // Full-screen create flows (cover the shell).
    GoRoute(path: '/expense', builder: (_, __) => const AddExpenseScreen()),
    GoRoute(
      path: '/create-trip',
      builder: (_, __) => const CreateItineraryScreen(),
    ),
    GoRoute(path: '/checkin', builder: (_, __) => const CheckinScreen()),
    GoRoute(path: '/join-trip', builder: (_, __) => const JoinTripScreen()),
    GoRoute(path: '/camera', builder: (_, __) => const CameraScreen()),
    GoRoute(path: '/place', builder: (_, __) => const PlaceDetailScreen()),
    GoRoute(path: '/my-trip', builder: (_, __) => const MyTripDetailScreen()),
    GoRoute(
      path: '/notifications',
      builder: (_, __) => const NotificationsScreen(),
    ),
    // Main shell: 4 branches.
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const FeedScreen()),
            GoRoute(
              path: '/home/post',
              builder: (_, __) => const PostDetailScreen(),
            ),
            GoRoute(
              path: '/home/trip',
              builder: (_, __) => const TripDetailScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/map', builder: (_, __) => const HomeMapScreen()),
            GoRoute(
              path: '/map/explore',
              builder: (_, __) => const ExploreScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/chat', builder: (_, __) => const ChatScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
            GoRoute(
              path: '/profile/settings',
              builder: (_, __) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Shell scaffold: shows the current branch + floating pill bottom nav.
/// Holds the + menu open state; the menu overlays the current screen
/// with a dimmed background (phone_13).
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _plusOpen = false;

  void _goBranch(int index) {
    setState(() => _plusOpen = false);
    widget.navigationShell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          widget.navigationShell,
          if (_plusOpen)
            GestureDetector(
              onTap: () => setState(() => _plusOpen = false),
              child: Container(color: Colors.black45),
            ),
          if (_plusOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 96,
              child: PlusMenu(
                onClose: () => setState(() => _plusOpen = false),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomNav(
              currentIndex: widget.navigationShell.currentIndex,
              onTap: _goBranch,
              onPlusTap: () => setState(() => _plusOpen = !_plusOpen),
              plusOpen: _plusOpen,
            ),
          ),
        ],
      ),
    );
  }
}
