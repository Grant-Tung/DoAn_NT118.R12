import 'package:go_router/go_router.dart';

import '../../features/itinerary_export/presentation/itinerary_export_screen.dart';

List<RouteBase> buildItineraryExportRoutes() => [
  GoRoute(
    path: '/trips/:id/export',
    name: 'itineraryExport',
    builder: (context, state) => ItineraryExportScreen(
      tripId: state.pathParameters['id'] ?? '',
    ),
  ),
];
