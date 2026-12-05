import 'package:go_router/go_router.dart';

import '../../features/stars/presentation/stars_screen.dart';

List<RouteBase> buildStarsRoutes() => [
  GoRoute(
    path: '/stars',
    name: 'stars',
    builder: (context, state) => const StarsScreen(),
  ),
];
