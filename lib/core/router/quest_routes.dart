import 'package:go_router/go_router.dart';
import '../../features/quest/presentation/quest_ar_screen.dart';
import '../../features/quest/presentation/quest_builder_screen.dart';
import '../../features/quest/presentation/quest_screen.dart';

/// Nhóm route `quest_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildQuestRoutes() => [
  GoRoute(
    path: '/quests',
    name: 'quests',
    builder: (context, state) => const QuestListScreen(),
  ),
  GoRoute(
    path: '/quests/builder',
    name: 'questBuilder',
    builder: (context, state) => const QuestBuilderScreen(),
  ),
  GoRoute(
    // P2-2: màn giải thích AR chưa khả dụng (không có endpoint/marker thật).
    path: '/quests/ar',
    name: 'questAr',
    builder: (context, state) => const QuestArScreen(),
  ),
];
