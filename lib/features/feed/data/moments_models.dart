/// Model Moments bạn bè (P1-12).
///
/// Shape theo `FeedItemOut` mà backend-full trả ở GET
/// `/v1/api/following/moments` (`backend/app/routers/feed_checkins.py`) —
/// toàn bộ là SUY LUẬN, chưa đối chiếu traffic thật nên mọi field đều
/// chịu được thiếu/null. Moments = bài đăng + check-in mới của người tôi
/// đang theo dõi (không phải story 24h riêng).
class Moment {
  const Moment({
    required this.id,
    required this.kind,
    required this.userId,
    this.text,
    this.caption,
    this.photoUrls = const [],
    this.placeId,
    this.createdAt,
  });

  factory Moment.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photoUrls'] ?? json['photo_urls'];
    return Moment(
      id: json['id'] as String? ?? '',
      kind: (json['kind'] as String?) ?? 'post',
      userId:
          (json['userId'] as String?) ?? (json['user_id'] as String?) ?? '',
      text: json['text'] as String?,
      caption: json['caption'] as String?,
      photoUrls: rawPhotos is List
          ? rawPhotos.whereType<String>().toList()
          : const [],
      placeId:
          (json['placeId'] as String?) ?? (json['place_id'] as String?),
      createdAt:
          (json['createdAt'] as String?) ?? (json['created_at'] as String?),
    );
  }

  final String id;
  final String kind; // 'post' | 'checkin'
  final String userId;
  final String? text;
  final String? caption;
  final List<String> photoUrls;
  final String? placeId;
  final String? createdAt;

  String get displayText {
    final t = (text ?? caption ?? '').trim();
    return t.isEmpty ? (kind == 'checkin' ? 'đã check-in' : '') : t;
  }

  bool get isCheckin => kind == 'checkin';
}
