import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quest_builder_models.dart';
import '../data/quest_builder_repository.dart';

class QuestBuilderState {
  const QuestBuilderState({
    this.drafts = const [],
    this.isLoading = false,
    this.error,
    this.lastSaved,
  });

  final List<QuestDraft> drafts;
  final bool isLoading;
  final String? error;
  final String? lastSaved;

  QuestBuilderState copyWith({
    List<QuestDraft>? drafts,
    bool? isLoading,
    String? error,
    String? lastSaved,
  }) => QuestBuilderState(
    drafts: drafts ?? this.drafts,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    lastSaved: lastSaved ?? this.lastSaved,
  );
}

class QuestBuilderNotifier extends Notifier<QuestBuilderState> {
  @override
  QuestBuilderState build() {
    Future.microtask(load);
    return const QuestBuilderState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final drafts = await ref
          .read(questBuilderRepositoryProvider)
          .getDrafts();
      state = state.copyWith(drafts: drafts, isLoading: false);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được quest đã dựng. Kiểm tra mạng rồi thử lại.',
      );
    }
  }

  Future<QuestDraft?> save(QuestDraft draft) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final repo = ref.read(questBuilderRepositoryProvider);
      final saved = draft.id.isEmpty
          ? await repo.createDraft(draft)
          : await repo.updateDraft(draft);
      final drafts = List<QuestDraft>.from(state.drafts);
      final idx = drafts.indexWhere((d) => d.id == saved.id);
      if (idx >= 0) {
        drafts[idx] = saved;
      } else {
        drafts.insert(0, saved);
      }
      state = state.copyWith(
        drafts: drafts,
        isLoading: false,
        lastSaved: 'Đã lưu "${saved.title}"',
      );
      return saved;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không lưu được. Kiểm tra mạng rồi thử lại.',
      );
      return null;
    }
  }

  Future<void> publish(String draftId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final published = await ref
          .read(questBuilderRepositoryProvider)
          .publishDraft(draftId);
      final drafts = state.drafts
          .map((d) => d.id == draftId ? published : d)
          .toList();
      state = state.copyWith(
        drafts: drafts,
        isLoading: false,
        lastSaved: 'Đã phát hành "${published.title}" — quest sẽ xuất hiện ở danh sách chung.',
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không phát hành được. Kiểm tra mạng rồi thử lại.',
      );
    }
  }
}

final questBuilderProvider =
    NotifierProvider<QuestBuilderNotifier, QuestBuilderState>(
      QuestBuilderNotifier.new,
    );
