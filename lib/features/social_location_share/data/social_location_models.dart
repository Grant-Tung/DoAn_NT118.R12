/// Model chia sẻ vị trí xã hội (P1-11).
///
/// Shape theo backend-full — toàn bộ là SUY LUẬN, chưa đối chiếu traffic
/// thật nên mọi field đều chịu được thiếu/null.
/// Lưu ý: endpoint `/social-location/jobs/` là MOCK — server trả job
/// "done" ngay với candidates lấy từ bảng places có sẵn, chưa trích
/// địa điểm thật từ link (xem `backend/app/routers/system.py`).
class SocialLocationJob {
  const SocialLocationJob({
    required this.id,
    required this.url,
    required this.status,
    this.candidates = const [],
    this.note,
  });

  factory SocialLocationJob.fromJson(Map<String, dynamic> json) {
    final rawCandidates = json['candidates'];
    var candidates = const <PlaceCandidate>[];
    if (rawCandidates is List) {
      candidates = rawCandidates
          .whereType<Map<String, dynamic>>()
          .map(PlaceCandidate.fromJson)
          .toList();
    }
    return SocialLocationJob(
      id: json['id'] as String? ?? '',
      url: json['url'] as String? ?? '',
      status: (json['status'] as String?) ?? 'pending',
      candidates: candidates,
      note: json['note'] as String?,
    );
  }

  final String id;
  final String url;
  final String status;
  final List<PlaceCandidate> candidates;
  final String? note;
}

class PlaceCandidate {
  const PlaceCandidate({required this.placeId, required this.name});

  factory PlaceCandidate.fromJson(Map<String, dynamic> json) =>
      PlaceCandidate(
        placeId:
            (json['placeId'] as String?) ?? (json['place_id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
      );

  final String placeId;
  final String name;
}

/// Vùng riêng tư: vị trí không chia sẻ với ai (vd: nhà riêng).
/// Shape theo `PrivacyZoneOut` trong `backend/app/schemas_money.py`.
class PrivacyZone {
  const PrivacyZone({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.radiusM,
  });

  factory PrivacyZone.fromJson(Map<String, dynamic> json) => PrivacyZone(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    lat:
        (json['lat'] as num?)?.toDouble() ??
        (json['latitude'] as num?)?.toDouble() ??
        0,
    lng:
        (json['lng'] as num?)?.toDouble() ??
        (json['longitude'] as num?)?.toDouble() ??
        0,
    radiusM:
        (json['radiusM'] as num?)?.toInt() ??
        (json['radius_m'] as num?)?.toInt() ??
        0,
  );

  final String id;
  final String name;
  final double lat;
  final double lng;
  final int radiusM;
}

/// Ai được xem vị trí của tôi — lưu local (chưa có endpoint server cho
/// cài đặt này; vùng riêng tư thì có `/me/privacy-zones`).
enum LocationAudience { everyone, friends, onlyMe }

extension LocationAudienceLabel on LocationAudience {
  String get label {
    switch (this) {
      case LocationAudience.everyone:
        return 'Mọi người';
      case LocationAudience.friends:
        return 'Chỉ bạn bè';
      case LocationAudience.onlyMe:
        return 'Chỉ mình tôi';
    }
  }
}
