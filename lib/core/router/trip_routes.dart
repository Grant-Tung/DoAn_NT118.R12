import 'package:go_router/go_router.dart';
import '../../features/budget/presentation/add_expense_screen.dart';
import '../../features/checkin/presentation/camera_screen.dart';
import '../../features/checkin/presentation/checkin_screen.dart';
import '../../features/tracker/presentation/tracker_screen.dart';
import '../../features/trip_detail/presentation/ai_trip_screen.dart';
import '../../features/trip_detail/presentation/create_trip_screen.dart';
import '../../features/trip_detail/presentation/join_trip_screen.dart';
import '../../features/trip_detail/presentation/shared_trip_screen.dart';
import '../../features/trip_detail/presentation/trip_detail_screen.dart';
import '../../features/trip_detail/presentation/trip_list_screen.dart';

/// Nhóm route `trip_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildTripRoutes() => [
  GoRoute(
    path: '/trips',
    name: 'trips',
    builder: (context, state) => const TripListScreen(),
  ),
  GoRoute(
    path: '/trips/create',
    name: 'tripCreate',
    builder: (context, state) => const CreateTripScreen(),
  ),
  GoRoute(
    path: '/ai-trip',
    name: 'aiTrip',
    builder: (context, state) => const AiTripScreen(),
  ),
  GoRoute(
    path: '/trips/join',
    name: 'tripJoin',
    builder: (context, state) => const JoinTripScreen(),
  ),
  GoRoute(
    path: '/trips/:id',
    name: 'tripDetail',
    builder: (context, state) =>
        TripDetailScreen(tripId: state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/shared-trip/:id',
    name: 'sharedTripDetail',
    builder: (context, state) =>
        SharedTripDetailScreen(tripId: state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/budget/add',
    name: 'budgetAdd',
    builder: (context, state) =>
        AddExpenseScreen(tripId: state.uri.queryParameters['tripId']),
  ),
  GoRoute(
    path: '/checkin',
    name: 'checkin',
    builder: (context, state) => const CheckinScreen(),
  ),
  GoRoute(
    path: '/camera',
    name: 'camera',
    builder: (context, state) => const CameraScreen(),
  ),
  GoRoute(
    path: '/tracker',
    name: 'tracker',
    builder: (context, state) => const TrackerScreen(),
  ),
];
