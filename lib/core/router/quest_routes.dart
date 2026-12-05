import 'package:go_router/go_router.dart';
import '../../features/quest/presentation/quest_screen.dart';

/// Nhóm route `quest_routes` theo mục 3.3 đặc tả.
List<RouteBase> buildQuestRoutes() => [
  GoRoute(
    path: '/quests',
    name: 'quests',
    builder: (context, state) => const QuestListScreen(),
  ),
];
