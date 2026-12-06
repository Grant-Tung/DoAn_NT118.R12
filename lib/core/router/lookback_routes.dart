import 'package:go_router/go_router.dart';

import '../../features/trip_lookback/presentation/lookback_detail_screen.dart';
import '../../features/trip_lookback/presentation/lookback_screen.dart';

/// Route trip lookback (Đợt 3 — C9): danh sách trip đã qua + chi tiết
/// nhìn lại 1 trip.
List<RouteBase> buildLookbackRoutes() => [
  GoRoute(
    path: '/lookback',
    name: 'lookback',
    builder: (context, state) => const LookbackScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: 'lookbackDetail',
        builder: (context, state) => LookbackDetailScreen(
          tripId: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  ),
];
