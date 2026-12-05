import 'package:go_router/go_router.dart';

import '../../features/search/presentation/search_screen.dart';

List<RouteBase> buildSearchRoutes() => [
  GoRoute(
    path: '/search',
    name: 'search',
    builder: (context, state) => const SearchScreen(),
  ),
];
