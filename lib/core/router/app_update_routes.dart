import 'package:go_router/go_router.dart';

import '../../features/app_update/presentation/app_update_screen.dart';

List<RouteBase> buildAppUpdateRoutes() => [
  GoRoute(
    path: '/app-update',
    name: 'appUpdate',
    builder: (context, state) => const AppUpdateScreen(),
  ),
];
