import 'package:go_router/go_router.dart';

import '../../features/travel_book/presentation/travel_book_screen.dart';

/// Route Travel book (P1-1). tripId (query) để mở kèm nút tạo sách từ trip.
List<RouteBase> buildTravelBookRoutes() => [
  GoRoute(
    path: '/travel-book',
    name: 'travelBook',
    builder: (context, state) => TravelBookScreen(
      tripId: state.uri.queryParameters['tripId'],
    ),
  ),
];
