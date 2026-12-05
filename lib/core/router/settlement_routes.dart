import 'package:go_router/go_router.dart';
import '../../features/budget/presentation/settlement_screen.dart';

/// Nhóm route quyết toán (P1-8).
List<RouteBase> buildSettlementRoutes() => [
  GoRoute(
    path: '/trips/:id/settlement',
    name: 'tripSettlement',
    builder: (context, state) =>
        SettlementScreen(tripId: state.pathParameters['id'] ?? ''),
  ),
];
