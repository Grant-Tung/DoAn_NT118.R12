import 'package:go_router/go_router.dart';

import '../../features/moderation/presentation/my_reports_screen.dart';

List<RouteBase> buildModerationRoutes() => [
  GoRoute(
    path: '/my-reports',
    name: 'myReports',
    builder: (context, state) => const MyReportsScreen(),
  ),
];
