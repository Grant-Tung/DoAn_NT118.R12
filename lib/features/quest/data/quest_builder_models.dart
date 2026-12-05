/// Model trình dựng quest — khớp schema backend-full
/// (schemas_commerce_ai.py: QuestDraftCreate/Update/Out).
/// `data` là dict tự do; app lưu checkpoints trong data['checkpoints']:
/// [{id, question, answer, hint, placeId}]. Mọi shape backend đều là
/// SUY LUẬN nên fromJson chịu được field thiếu/null.
class QuestDraftCheckpoint {
  const QuestDraftCheckpoint({
    required this.id,
    this.question = '',
    this.answer = '',
    this.hint = '',
    this.placeId = '',
  });

  factory QuestDraftCheckpoint.fromJson(Map<String, dynamic> json) =>
      QuestDraftCheckpoint(
        id: (json['id'] as Object?)?.toString() ?? '',
        question: (json['question'] as String?) ?? '',
        answer: (json['answer'] as String?) ?? '',
        hint: (json['hint'] as String?) ?? '',
        placeId:
            (json['placeId'] as Object?)?.toString() ??
            (json['place_id'] as Object?)?.toString() ??
            '',
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'question': question,
    'answer': answer,
    'hint': hint,
    'placeId': placeId,
  };

  final String id;
  final String question;
  final String answer;
  final String hint;
  final String placeId;

  QuestDraftCheckpoint copyWith({
    String? question,
    String? answer,
    String? hint,
    String? placeId,
  }) => QuestDraftCheckpoint(
    id: id,
    question: question ?? this.question,
    answer: answer ?? this.answer,
    hint: hint ?? this.hint,
    placeId: placeId ?? this.placeId,
  );
}

class QuestDraft {
  const QuestDraft({
    required this.id,
    this.title = '',
    this.status = 'draft',
    this.checkpoints = const [],
  });

  factory QuestDraft.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    final cps = <QuestDraftCheckpoint>[];
    if (data is Map) {
      final raw = data['checkpoints'];
      if (raw is List) {
        for (var i = 0; i < raw.length; i++) {
          final c = raw[i];
          if (c is Map<String, dynamic>) {
            cps.add(QuestDraftCheckpoint.fromJson(c));
          } else if (c is Map) {
            cps.add(
              QuestDraftCheckpoint.fromJson(Map<String, dynamic>.from(c)),
            );
          }
        }
      }
    }
    return QuestDraft(
      id: (json['id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Quest chưa đặt tên',
      status: (json['status'] as String?) ?? 'draft',
      checkpoints: cps,
    );
  }

  Map<String, dynamic> toCreateJson() => {
    'title': title,
    'status': status,
    'data': {
      'checkpoints': checkpoints.map((c) => c.toJson()).toList(),
    },
  };

  Map<String, dynamic> toUpdateJson() => toCreateJson();

  final String id;
  final String title;
  final String status; // draft | published
  final List<QuestDraftCheckpoint> checkpoints;

  bool get isPublished => status == 'published';

  QuestDraft copyWith({
    String? title,
    String? status,
    List<QuestDraftCheckpoint>? checkpoints,
  }) => QuestDraft(
    id: id,
    title: title ?? this.title,
    status: status ?? this.status,
    checkpoints: checkpoints ?? this.checkpoints,
  );
}
