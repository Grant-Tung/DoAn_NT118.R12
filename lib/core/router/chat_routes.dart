import 'package:go_router/go_router.dart';
import '../../features/chat/presentation/chat_detail_screen.dart';

/// Nhóm route `chat_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildChatRoutes() => [
  GoRoute(
    path: '/chat/:id',
    name: 'chatDetail',
    builder: (context, state) =>
        ChatDetailScreen(conversationId: state.pathParameters['id'] ?? ''),
  ),
];
