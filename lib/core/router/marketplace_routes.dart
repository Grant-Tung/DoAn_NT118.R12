import 'package:go_router/go_router.dart';
import '../../features/marketplace/presentation/marketplace_screen.dart';

/// Nhóm route `marketplace_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildMarketplaceRoutes() => [
  GoRoute(
    path: '/marketplace',
    name: 'marketplace',
    builder: (context, state) => const MarketplaceScreen(),
  ),
];
