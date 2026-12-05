import 'package:go_router/go_router.dart';

import '../../features/partner/presentation/partner_onboarding_screen.dart';
import '../../features/partner/presentation/partner_screen.dart';

List<RouteBase> buildPartnerRoutes() => [
  GoRoute(
    path: '/partner',
    name: 'partner',
    builder: (context, state) => const PartnerScreen(),
    routes: [
      GoRoute(
        path: 'onboarding',
        name: 'partnerOnboarding',
        builder: (context, state) => const PartnerOnboardingScreen(),
      ),
    ],
  ),
];
