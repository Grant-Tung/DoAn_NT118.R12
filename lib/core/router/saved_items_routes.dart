import 'package:go_router/go_router.dart';

import '../../features/saved_items/presentation/saved_collections_screen.dart';

List<RouteBase> buildSavedItemsRoutes() => [
  GoRoute(
    path: '/saved-collections',
    name: 'savedCollections',
    builder: (context, state) => const SavedCollectionsScreen(),
  ),
];
