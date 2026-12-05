import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/assistant_repository.dart';

/// State hội thoại trợ lý hiện tại (`GET /assistant/conversation`).
///
/// WIRING (chưa áp dụng): màn Trò chuyện (`lib/features/chat/**`)
/// thuộc agent khác nên chưa nối UI — khi được phép, trong Chat inbox
/// dùng `ref.watch(assistantProvider)` để mở đúng thread hiện tại thay
/// vì chỉ liệt kê `GET /assistant/conversations` (có thể trả [] khi
/// chưa có thread nào, xem BAO-CAO §4 Chat).
class AssistantState {
  const AssistantState({this.conversation, this.isLoading = false, this.error});

  final AssistantConversation? conversation;
  final bool isLoading;
  final String? error;

  AssistantState copyWith({
    AssistantConversation? conversation,
    bool? isLoading,
    String? error,
  }) => AssistantState(
    conversation: conversation ?? this.conversation,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class AssistantNotifier extends Notifier<AssistantState> {
  @override
  AssistantState build() {
    Future.microtask(load);
    return const AssistantState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final conversation = await ref
          .read(assistantRepositoryProvider)
          .getCurrentConversation();
      state = state.copyWith(conversation: conversation, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được hội thoại trợ lý: $e',
      );
    }
  }
}

final assistantProvider =
    NotifierProvider<AssistantNotifier, AssistantState>(
      AssistantNotifier.new,
    );
