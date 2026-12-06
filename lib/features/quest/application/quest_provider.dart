import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quest_models.dart';
import '../data/quest_repository.dart';

class QuestState {
  const QuestState({
    this.quests = const [],
    this.selectedQuest,
    this.currentRun,
    this.isLoading = false,
    this.error,
    this.lastHint,
  });

  final List<Quest> quests;
  final Quest? selectedQuest;
  final QuestRun? currentRun;
  final bool isLoading;
  final String? error;
  final String? lastHint;

  QuestState copyWith({
    List<Quest>? quests,
    Quest? selectedQuest,
    QuestRun? currentRun,
    bool? isLoading,
    String? error,
    String? lastHint,
  }) => QuestState(
    quests: quests ?? this.quests,
    selectedQuest: selectedQuest ?? this.selectedQuest,
    currentRun: currentRun ?? this.currentRun,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    lastHint: lastHint,
  );
}

class QuestNotifier extends Notifier<QuestState> {
  // Dùng cho quest mock fallback (server không có quest): chơi local.
  final QuestRepository _mockRepo = MockQuestRepository();

  @override
  QuestState build() {
    Future.microtask(load);
    return const QuestState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final quests = await ref.read(questRepositoryProvider).getQuests();
      state = state.copyWith(quests: quests, isLoading: false);
    } catch (_) {
      // Offline / server lỗi: giữ quiz mock để vẫn chơi được. Không
      // hiện raw exception — chỉ báo ngắn gọn là đang dùng bản mẫu.
      state = state.copyWith(
        quests: mockQuests(),
        isLoading: false,
        error: 'Không tải được quest từ server, đang dùng bản quiz mẫu.',
      );
    }
  }

  QuestRepository _repoFor(Quest quest) =>
      quest.fromServer ? ref.read(questRepositoryProvider) : _mockRepo;

  Future<void> startRun(Quest quest) async {
    state = state.copyWith(
      selectedQuest: quest,
      currentRun: null,
      lastHint: null,
      error: null,
    );
    try {
      final run = await _repoFor(quest).startRun(quest.id);
      state = state.copyWith(currentRun: run);
    } catch (_) {
      state = state.copyWith(
        error: 'Không bắt đầu được lượt chơi. Kiểm tra mạng rồi thử lại.',
      );
    }
  }

  QuestCheckpoint? get currentCheckpoint {
    final quest = state.selectedQuest;
    final run = state.currentRun;
    if (quest == null || run == null) return null;
    final id = run.currentCheckpoint;
    if (id == null) return null;
    for (final cp in quest.checkpoints) {
      if (cp.id == id) return cp;
    }
    return quest.checkpoints.isNotEmpty ? quest.checkpoints.first : null;
  }

  int get currentCheckpointIndex {
    final quest = state.selectedQuest;
    final cp = currentCheckpoint;
    if (quest == null || cp == null) return 0;
    final i = quest.checkpoints.indexWhere((c) => c.id == cp.id);
    return i == -1 ? 0 : i;
  }

  /// Trả lời checkpoint hiện tại. Đúng -> true (cập nhật run, có thể đã
  /// xong); sai -> false và ghi hint vào state.lastHint.
  Future<bool> answer(String answer) async {
    final quest = state.selectedQuest;
    final run = state.currentRun;
    final cp = currentCheckpoint;
    if (quest == null || run == null || cp == null) return false;
    try {
      final next = await _repoFor(
        quest,
      ).answerCheckpoint(run.id, cp.id, answer);
      state = state.copyWith(currentRun: next, lastHint: null);
      return true;
    } on QuestWrongAnswer catch (e) {
      state = state.copyWith(lastHint: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        lastHint: 'Trả lời thất bại. Kiểm tra mạng rồi thử lại.',
      );
      return false;
    }
  }
}

final questProvider = NotifierProvider<QuestNotifier, QuestState>(
  QuestNotifier.new,
);
