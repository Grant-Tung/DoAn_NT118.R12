import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'quest_builder_models.dart';

abstract interface class QuestBuilderRepository {
  Future<List<QuestDraft>> getDrafts();
  Future<QuestDraft> createDraft(QuestDraft draft);
  Future<QuestDraft> updateDraft(QuestDraft draft);
  Future<QuestDraft> publishDraft(String draftId);
}

class MockQuestBuilderRepository implements QuestBuilderRepository {
  final List<QuestDraft> _drafts = [];

  @override
  Future<List<QuestDraft>> getDrafts() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_drafts);
  }

  @override
  Future<QuestDraft> createDraft(QuestDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final saved = QuestDraft(
      id: 'draft_${DateTime.now().millisecondsSinceEpoch}',
      title: draft.title,
      status: draft.status,
      checkpoints: draft.checkpoints,
    );
    _drafts.insert(0, saved);
    return saved;
  }

  @override
  Future<QuestDraft> updateDraft(QuestDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final idx = _drafts.indexWhere((d) => d.id == draft.id);
    if (idx >= 0) _drafts[idx] = draft;
    return draft;
  }

  @override
  Future<QuestDraft> publishDraft(String draftId) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final idx = _drafts.indexWhere((d) => d.id == draftId);
    if (idx < 0) throw Exception('Không tìm thấy bản nháp');
    final published = _drafts[idx].copyWith(status: 'published');
    _drafts[idx] = published;
    return published;
  }
}

class RemoteQuestBuilderRepository implements QuestBuilderRepository {
  RemoteQuestBuilderRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<QuestDraft>> getDrafts() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.questBuilder,
      queryParameters: {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(QuestDraft.fromJson)
        .toList();
  }

  @override
  Future<QuestDraft> createDraft(QuestDraft draft) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.questBuilder,
      data: draft.toCreateJson(),
    );
    return QuestDraft.fromJson(res.data ?? const {});
  }

  @override
  Future<QuestDraft> updateDraft(QuestDraft draft) async {
    final res = await _dioClient.dio.patch<Map<String, dynamic>>(
      '${ApiConfig.questBuilder}/${draft.id}',
      data: draft.toUpdateJson(),
    );
    return QuestDraft.fromJson(res.data ?? const {});
  }

  @override
  Future<QuestDraft> publishDraft(String draftId) async {
    final res = await _dioClient.dio.patch<Map<String, dynamic>>(
      '${ApiConfig.questBuilder}/$draftId',
      data: {'status': 'published'},
    );
    return QuestDraft.fromJson(res.data ?? const {});
  }
}

final questBuilderRepositoryProvider = Provider<QuestBuilderRepository>((
  ref,
) {
  if (EnvConfig.useMock) return MockQuestBuilderRepository();
  return RemoteQuestBuilderRepository(ref.watch(dioClientProvider));
});
