import 'package:go_router/go_router.dart';

import '../../features/subscription/presentation/subscription_screen.dart';

List<RouteBase> buildSubscriptionRoutes() => [
  GoRoute(
    path: '/subscription',
    name: 'subscription',
    builder: (context, state) => const SubscriptionScreen(),
  ),
];
