import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/onboarding/presentation/legal_consent_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';

/// Nhóm route `core_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildCoreRoutes() => [
  GoRoute(
    path: '/splash',
    name: 'splash',
    builder: (context, state) => const SplashScreen(),
  ),
  GoRoute(
    path: '/onboarding',
    name: 'onboarding',
    builder: (context, state) => const OnboardingScreen(),
  ),
  GoRoute(
    path: '/legal',
    name: 'legal',
    builder: (context, state) => const LegalConsentScreen(),
  ),
  GoRoute(
    path: '/auth',
    name: 'auth',
    builder: (context, state) => const AuthScreen(),
  ),
];
