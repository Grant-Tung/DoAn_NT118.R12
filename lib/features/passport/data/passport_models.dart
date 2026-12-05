/// Model Hộ chiếu (Passport) — khớp shape backend SUY LUẬN
/// (`GET /v1/api/passport`, `/timeline`, `/map`, `/locations-map`,
/// `/users/{id}` — xem `backend/app/routers/money.py`).
///
/// LƯU Ý: số liệu (số tỉnh, số tem) lấy HOÀN TOÀN từ server. TUYỆT ĐỐI
/// KHÔNG dùng số 18/34 từ ảnh marketing cũ — bản mock đó đã bị xóa khỏi
/// Profile theo audit (xem MEMORY.md §4.4).
class Passport {
  const Passport({
    this.visitedWards = const [],
    this.provinces = const [],
    this.stamps = 0,
  });

  /// Các xã/phường đã đến (tên).
  final List<String> visitedWards;

  /// Các tỉnh/thành đã đến (tên).
  final List<String> provinces;

  /// Số tem = số lần check-in đã ghi nhận.
  final int stamps;

  factory Passport.fromJson(Map<String, dynamic> json) {
    List<String> strings(dynamic v) {
      if (v is! List) return const [];
      return v.map((e) => e.toString()).toList();
    }

    return Passport(
      visitedWards: strings(json['visitedWards']),
      provinces: strings(json['provinces']),
      stamps: (json['stamps'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 1 mốc trong timeline hộ chiếu (`GET /passport/timeline`).
class PassportTimelineItem {
  const PassportTimelineItem({
    this.ward,
    this.province,
    this.placeName,
    this.lat,
    this.lng,
    this.visitedAt,
  });

  final String? ward;
  final String? province;
  final String? placeName;
  final double? lat;
  final double? lng;
  final DateTime? visitedAt;

  factory PassportTimelineItem.fromJson(Map<String, dynamic> json) =>
      PassportTimelineItem(
        ward: json['ward'] as String?,
        province: json['province'] as String?,
        placeName: json['placeName'] as String?,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        visitedAt: json['visitedAt'] is String
            ? DateTime.tryParse(json['visitedAt'] as String)
            : null,
      );

  /// Tên hiển thị: ưu tiên tên địa điểm, rồi phường/xã, rồi tỉnh.
  String get displayName =>
      placeName ?? ward ?? province ?? 'Địa điểm đã đến';
}

/// 1 điểm đã đến trên bản đồ (`GET /passport/map`).
class PassportMapPoint {
  const PassportMapPoint({
    this.lat,
    this.lng,
    this.name,
    this.ward,
    this.province,
  });

  final double? lat;
  final double? lng;
  final String? name;
  final String? ward;
  final String? province;

  factory PassportMapPoint.fromJson(Map<String, dynamic> json) =>
      PassportMapPoint(
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        name: json['name'] as String?,
        ward: json['ward'] as String?,
        province: json['province'] as String?,
      );

  bool get hasCoords => lat != null && lng != null;
}

/// 1 vị trí đã đến (`GET /passport/locations-map`).
class PassportLocation {
  const PassportLocation({this.lat, this.lng, this.name, this.visitedAt});

  final double? lat;
  final double? lng;
  final String? name;
  final DateTime? visitedAt;

  factory PassportLocation.fromJson(Map<String, dynamic> json) =>
      PassportLocation(
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        name: json['name'] as String?,
        visitedAt: json['visitedAt'] is String
            ? DateTime.tryParse(json['visitedAt'] as String)
            : null,
      );

  bool get hasCoords => lat != null && lng != null;
}
