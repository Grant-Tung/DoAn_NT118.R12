import 'package:go_router/go_router.dart';

import '../../features/booking/presentation/my_bookings_screen.dart';

/// Nhóm route `booking_routes`: danh sách đơn đặt của tôi.
List<RouteBase> buildBookingRoutes() => [
  GoRoute(
    path: '/bookings',
    name: 'bookings',
    builder: (context, state) => const MyBookingsScreen(),
  ),
];
