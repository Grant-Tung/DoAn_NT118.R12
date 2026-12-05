/// Model Quest / QuestRun — khớp schema backend-full
/// (schemas_commerce_ai.py: QuestOut, QuestRunOut; checkpoint là JSON
/// trong Quest.checkpoints: {id, place_id, question, answer, hint}).
/// Mọi shape backend đều là SUY LUẬN nên fromJson chịu được field thiếu/null.
class QuestCheckpoint {
  const QuestCheckpoint({
    required this.id,
    this.placeId,
    this.question = '',
    this.hint,
    this.choices = const [],
    this.correctAnswer,
  });

  factory QuestCheckpoint.fromJson(Map<String, dynamic> json, [int index = 0]) {
    final rawId = (json['id'] as Object?)?.toString();
    // §6.2-12: server trả `place_id` (snake_case) — trước đây chỉ đọc
    // `placeId` nên quest từ server luôn mất placeId, nút gợi ý
    // nóng/lạnh không bao giờ hiện.
    final placeId =
        (json['placeId'] as Object?)?.toString() ??
        (json['place_id'] as Object?)?.toString();
    return QuestCheckpoint(
      // Server cần id để khớp đáp án; seed/test dùng "cp1", "cp2"...
      // Nếu backend không trả id thì dùng place_id, cuối cùng là vị trí.
      id: (rawId != null && rawId.isNotEmpty)
          ? rawId
          : (placeId != null && placeId.isNotEmpty)
              ? placeId
              : 'cp${index + 1}',
      placeId: placeId,
      question: (json['question'] as String?) ?? '',
      hint: json['hint'] as String?,
    );
  }

  final String id;
  final String? placeId;
  final String question;
  final String? hint;
  // Chỉ có ở mock local (quiz trắc nghiệm); quest từ server trả lời tự do.
  final List<String> choices;
  final String? correctAnswer;

  QuestCheckpoint copyWith({List<String>? choices, String? correctAnswer}) =>
      QuestCheckpoint(
        id: id,
        placeId: placeId,
        question: question,
        hint: hint,
        choices: choices ?? this.choices,
        correctAnswer: correctAnswer ?? this.correctAnswer,
      );
}

class Quest {
  const Quest({
    required this.id,
    required this.title,
    this.description = '',
    this.city = '',
    this.difficulty = 'easy',
    this.checkpoints = const [],
    this.rewardStars = 0,
    this.isPublic = true,
    this.fromServer = true,
  });

  factory Quest.fromJson(Map<String, dynamic> json) {
    final rawCps = json['checkpoints'];
    final cps = <QuestCheckpoint>[];
    if (rawCps is List) {
      for (var i = 0; i < rawCps.length; i++) {
        final c = rawCps[i];
        if (c is Map<String, dynamic>) {
          cps.add(QuestCheckpoint.fromJson(c, i));
        } else if (c is Map) {
          cps.add(QuestCheckpoint.fromJson(Map<String, dynamic>.from(c), i));
        }
      }
    }
    return Quest(
      id: (json['id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Quest',
      description: (json['description'] as String?) ?? '',
      city: (json['city'] as String?) ?? '',
      difficulty: (json['difficulty'] as String?) ?? 'easy',
      checkpoints: cps,
      rewardStars:
          (json['rewardStars'] as num?)?.toInt() ??
          (json['reward_stars'] as num?)?.toInt() ??
          0,
      isPublic: json['isPublic'] as bool? ?? true,
    );
  }

  final String id;
  final String title;
  final String description;
  final String city;
  final String difficulty;
  final List<QuestCheckpoint> checkpoints;
  final int rewardStars;
  final bool isPublic;
  // false = quiz mock local (server không trả quest nào / đang offline).
  final bool fromServer;
}

class QuestRun {
  const QuestRun({
    required this.id,
    required this.questId,
    this.status = 'playing',
    this.currentCheckpoint,
    this.visited = const [],
  });

  factory QuestRun.fromJson(Map<String, dynamic> json) {
    final state = json['state'];
    var visited = <String>[];
    if (state is Map) {
      final v = state['visited'];
      if (v is List) visited = v.map((e) => e.toString()).toList();
    }
    return QuestRun(
      id: (json['id'] as Object?)?.toString() ?? '',
      questId: (json['questId'] as Object?)?.toString() ?? '',
      status: (json['status'] as String?) ?? 'playing',
      currentCheckpoint: (json['currentCheckpoint'] as Object?)?.toString(),
      visited: visited,
    );
  }

  final String id;
  final String questId;
  final String status;
  final String? currentCheckpoint;
  final List<String> visited;

  bool get isFinished => status == 'finished';
}

/// Ném ra khi trả lời sai checkpoint — kèm gợi ý (hint) nếu server trả.
class QuestWrongAnswer implements Exception {
  const QuestWrongAnswer(this.message);
  final String message;
  @override
  String toString() => message;
}
