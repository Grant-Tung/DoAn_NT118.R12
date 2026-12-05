import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'quest_models.dart';

abstract interface class QuestRepository {
  Future<List<Quest>> getQuests({String? city, String? difficulty});
  Future<Quest> getQuest(String id);
  Future<QuestRun> startRun(String questId);
  Future<QuestRun> answerCheckpoint(
    String runId,
    String checkpointId,
    String answer,
  );
}

/// 2 quiz mock cũ trong quest_screen.dart, giữ làm fallback khi offline
/// hoặc server không trả quest nào. Đáp án trắc nghiệm chỉ có ở mock.
List<Quest> mockQuests() => [
  Quest(
    id: 'q_hn_1',
    title: 'Bí ẩn 36 Phố Phường',
    city: 'Hà Nội',
    difficulty: 'Dễ',
    rewardStars: 15,
    fromServer: false,
    checkpoints: [
      const QuestCheckpoint(
        id: 'cp1',
        question: 'Tháp Rùa nằm trên hồ nào ở trung tâm Hà Nội?',
        choices: ['Hồ Tây', 'Hồ Hoàn Kiếm', 'Hồ Trúc Bạch'],
        correctAnswer: 'Hồ Hoàn Kiếm',
      ),
    ],
  ),
  Quest(
    id: 'q_hue_1',
    title: 'Dấu ấn Cố Đô Huế',
    city: 'Huế',
    difficulty: 'Trung bình',
    rewardStars: 25,
    fromServer: false,
    checkpoints: [
      const QuestCheckpoint(
        id: 'cp1',
        question: 'Ngôi chùa nổi tiếng 7 tầng bên sông Hương là chùa nào?',
        choices: ['Chùa Thiên Mụ', 'Chùa Từ Đàm', 'Chùa Huyền Không'],
        correctAnswer: 'Chùa Thiên Mụ',
      ),
    ],
  ),
];

/// Khử trùng quest theo id, giữ lại item đầu tiên.
///
/// §6.2-12: backend seed chỉ có đúng 1 quest "Khám phá Phố cổ Hà Nội"
/// (`seed.py:360`, đã kiểm chứng `GET /quests` trả `total: 1`) và
/// Flutter cũng không gộp mock vào list server — 2 item trùng tên trên
/// máy test nhiều khả năng do DB trên PC bị seed 2 lần (2 row khác id,
/// cùng title). Dedupe theo id là phòng thủ đúng chỗ (khi trùng id);
/// nếu 2 row khác id mà cùng title thì đó là dữ liệu backend trùng,
/// không phải lỗi Flutter — xem báo cáo.
List<Quest> dedupeQuestsById(List<Quest> quests) {
  final seen = <String>{};
  return quests.where((q) => seen.add(q.id)).toList();
}

class MockQuestRepository implements QuestRepository {
  final Map<String, QuestRun> _runs = {};

  @override
  Future<List<Quest>> getQuests({String? city, String? difficulty}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    var list = mockQuests();
    if (city != null && city.isNotEmpty) {
      list = list.where((q) => q.city == city).toList();
    }
    return list;
  }

  @override
  Future<Quest> getQuest(String id) async =>
      mockQuests().firstWhere((q) => q.id == id);

  @override
  Future<QuestRun> startRun(String questId) async {
    final quest = mockQuests().firstWhere((q) => q.id == questId);
    final run = QuestRun(
      id: 'run_${DateTime.now().millisecondsSinceEpoch}',
      questId: questId,
      currentCheckpoint: quest.checkpoints.isNotEmpty
          ? quest.checkpoints.first.id
          : null,
    );
    _runs[run.id] = run;
    return run;
  }

  @override
  Future<QuestRun> answerCheckpoint(
    String runId,
    String checkpointId,
    String answer,
  ) async {
    final run = _runs[runId];
    if (run == null) throw const QuestWrongAnswer('Lượt chơi không tồn tại');
    final quest = mockQuests().firstWhere((q) => q.id == run.questId);
    final cp = quest.checkpoints.firstWhere(
      (c) => c.id == checkpointId,
      orElse: () => quest.checkpoints.first,
    );
    final expected = (cp.correctAnswer ?? '').trim().toLowerCase();
    if (expected.isNotEmpty &&
        answer.trim().toLowerCase() != expected) {
      throw const QuestWrongAnswer('Chưa đúng, thử lại nhé!');
    }
    final visited = [...run.visited, checkpointId];
    final remaining = quest.checkpoints
        .where((c) => !visited.contains(c.id))
        .toList();
    final done = QuestRun(
      id: run.id,
      questId: run.questId,
      status: remaining.isEmpty ? 'finished' : 'playing',
      currentCheckpoint: remaining.isNotEmpty ? remaining.first.id : null,
      visited: visited,
    );
    _runs[run.id] = done;
    return done;
  }
}

class RemoteQuestRepository implements QuestRepository {
  RemoteQuestRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<Quest>> getQuests({String? city, String? difficulty}) async {
    final query = <String, dynamic>{'limit': 50};
    if (city != null && city.isNotEmpty) query['city'] = city;
    if (difficulty != null && difficulty.isNotEmpty) {
      query['difficulty'] = difficulty;
    }
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.quests,
      queryParameters: query,
    );
    final list = dedupeQuestsById(
      (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Quest.fromJson)
          .toList(),
    );
    // Server không có quest nào thì fallback về quiz mock để màn hình
    // không trống trơn (ghi rõ trong UI là bản mock).
    return list.isEmpty ? mockQuests() : list;
  }

  @override
  Future<Quest> getQuest(String id) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.quests}/$id',
    );
    return Quest.fromJson(res.data ?? const {});
  }

  @override
  Future<QuestRun> startRun(String questId) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.questRuns,
      data: {'questId': questId},
    );
    return QuestRun.fromJson(res.data ?? const {});
  }

  @override
  Future<QuestRun> answerCheckpoint(
    String runId,
    String checkpointId,
    String answer,
  ) async {
    try {
      final res = await _dioClient.dio.post<Map<String, dynamic>>(
        '${ApiConfig.questRuns}/$runId/checkpoints',
        data: {'checkpointId': checkpointId, 'answer': answer},
      );
      return QuestRun.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        final detail = e.response?.data;
        final msg = detail is Map
            ? (detail['detail'] as String?) ?? 'Đáp án chưa đúng'
            : 'Đáp án chưa đúng';
        throw QuestWrongAnswer(msg);
      }
      rethrow;
    }
  }
}

final questRepositoryProvider = Provider<QuestRepository>((ref) {
  if (EnvConfig.useMock) return MockQuestRepository();
  return RemoteQuestRepository(ref.watch(dioClientProvider));
});
