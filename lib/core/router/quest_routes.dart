import 'package:go_router/go_router.dart';
import '../../features/quest/presentation/quest_ar_screen.dart';
import '../../features/quest/presentation/quest_builder_screen.dart';
import '../../features/quest/presentation/quest_screen.dart';

/// Nhóm route `quest_routes`.
///
/// Deep link QR checkpoint: `/quests?quest={id}&checkpoint=
/// {cpId}&answer={...}` — màn danh sách tự mở đúng quest và nộp đáp án.
List<RouteBase> buildQuestRoutes() => [
  GoRoute(
    path: '/quests',
    name: 'quests',
    builder: (context, state) => QuestListScreen(
      deepLinkQuestId: state.uri.queryParameters['quest'],
      deepLinkCheckpointId: state.uri.queryParameters['checkpoint'],
      deepLinkAnswer: state.uri.queryParameters['answer'],
    ),
  ),
  GoRoute(
    path: '/quests/builder',
    name: 'questBuilder',
    builder: (context, state) => const QuestBuilderScreen(),
  ),
  GoRoute(
    // màn giải thích chế độ AR.
    path: '/quests/ar',
    name: 'questAr',
    builder: (context, state) => const QuestArScreen(),
  ),
];
