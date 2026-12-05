import 'package:go_router/go_router.dart';

import '../../features/events/presentation/events_screen.dart';

List<RouteBase> buildEventsRoutes() => [
  GoRoute(
    path: '/events',
    name: 'events',
    builder: (context, state) => const EventsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: 'eventDetail',
        builder: (context, state) => EventDetailScreen(
          eventId: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  ),
];
