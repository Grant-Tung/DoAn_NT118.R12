import 'package:go_router/go_router.dart';

import '../../features/explore/presentation/food_detail_screen.dart';
import '../../features/explore/presentation/food_list_screen.dart';
import '../../features/explore/presentation/place_detail_screen.dart';
import '../../features/explore/presentation/suggestions_screen.dart';

/// Nhóm route `discovery_routes`.
List<RouteBase> buildDiscoveryRoutes() => [
  GoRoute(
    path: '/place/:id',
    name: 'placeDetail',
    builder: (context, state) =>
        PlaceDetailScreen(placeId: state.pathParameters['id'] ?? ''),
  ),
  GoRoute(
    path: '/foods',
    name: 'foodList',
    builder: (context, state) => FoodListScreen(
      initialTag: state.uri.queryParameters['tag'],
      initialCity: state.uri.queryParameters['city'],
    ),
  ),
  GoRoute(
    path: '/food/:id',
    name: 'foodDetail',
    builder: (context, state) =>
        FoodDetailScreen(foodId: state.pathParameters['id'] ?? ''),
  ),
  // Gợi ý vui chơi & lưu trú (chỉ tham khảo, không đặt chỗ).
  GoRoute(
    path: '/suggestions',
    name: 'suggestions',
    builder: (context, state) => const SuggestionsScreen(),
  ),
  GoRoute(
    path: '/suggestion/:id',
    name: 'suggestionDetail',
    builder: (context, state) =>
        SuggestionDetailScreen(itemId: state.pathParameters['id'] ?? ''),
  ),
  // Đường cũ của chợ đặt chỗ: chuyển về màn gợi ý để link cũ và
  // lối vào còn sót ở nơi khác không thành nút chết.
  GoRoute(
    path: '/marketplace',
    name: 'marketplaceAlias',
    builder: (context, state) => const SuggestionsScreen(),
  ),
];
