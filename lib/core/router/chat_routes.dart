import 'package:go_router/go_router.dart';
import '../../features/chat/presentation/chat_detail_screen.dart';

/// Nhóm route `chat_routes`.
List<RouteBase> buildChatRoutes() => [
  GoRoute(
    path: '/chat/:id',
    name: 'chatDetail',
    builder: (context, state) =>
        ChatDetailScreen(conversationId: state.pathParameters['id'] ?? ''),
  ),
];
