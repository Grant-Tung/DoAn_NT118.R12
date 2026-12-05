/// Model đóng góp địa điểm + đề xuất sửa địa điểm (P1-7).
///
/// Shape theo backend-full (`backend/app/schemas_system.py`) — toàn bộ
/// là SUY LUẬN, chưa đối chiếu traffic thật nên mọi field đều chịu được
/// thiếu/null.
class Contribution {
  const Contribution({
    required this.id,
    required this.mapsUrl,
    this.placeId,
    required this.status,
    this.createdAt,
  });

  factory Contribution.fromJson(Map<String, dynamic> json) => Contribution(
    id: json['id'] as String? ?? '',
    mapsUrl:
        (json['mapsUrl'] as String?) ?? (json['maps_url'] as String?) ?? '',
    placeId:
        (json['placeId'] as String?) ?? (json['place_id'] as String?),
    status: (json['status'] as String?) ?? 'pending',
    createdAt:
        (json['createdAt'] as String?) ?? (json['created_at'] as String?),
  );

  final String id;
  final String mapsUrl;
  final String? placeId;
  final String status;
  final String? createdAt;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  String get statusLabel {
    switch (status) {
      case 'approved':
        return 'Đã duyệt';
      case 'rejected':
        return 'Từ chối';
      default:
        return 'Chờ duyệt';
    }
  }
}

class PlaceEditSuggestion {
  const PlaceEditSuggestion({
    required this.id,
    required this.placeId,
    this.placeName,
    required this.field,
    required this.suggestedValue,
    required this.status,
    this.createdAt,
  });

  factory PlaceEditSuggestion.fromJson(Map<String, dynamic> json) =>
      PlaceEditSuggestion(
        id: json['id'] as String? ?? '',
        placeId:
            (json['placeId'] as String?) ?? (json['place_id'] as String?) ?? '',
        placeName: json['placeName'] as String?,
        field: json['field'] as String? ?? '',
        suggestedValue:
            (json['suggestedValue'] as String?) ??
            (json['suggested_value'] as String?) ??
            '',
        status: (json['status'] as String?) ?? 'pending',
        createdAt:
            (json['createdAt'] as String?) ??
            (json['created_at'] as String?),
      );

  final String id;
  final String placeId;
  final String? placeName;
  final String field;
  final String suggestedValue;
  final String status;
  final String? createdAt;

  String get statusLabel {
    switch (status) {
      case 'approved':
        return 'Đã duyệt';
      case 'rejected':
        return 'Từ chối';
      default:
        return 'Chờ duyệt';
    }
  }
}

/// Các trường cho phép đề xuất sửa (tên field gửi lên server theo
/// `PlaceEditSuggestionCreate.field` — chuỗi tự do, dùng nhãn tiếng Việt
/// làm field để admin đọc được).
class PlaceEditFields {
  const PlaceEditFields._();

  static const List<String> all = [
    'Tên địa điểm',
    'Mô tả',
    'Địa chỉ',
    'Giờ mở cửa',
    'Giá vé / chi phí',
    'Vị trí trên bản đồ',
    'Thông tin khác',
  ];
}
