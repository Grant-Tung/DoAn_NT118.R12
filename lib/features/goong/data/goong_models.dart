/// Gợi ý địa điểm từ Goong proxy (P2-8).
///
/// Backend `/v1/api/goong/*` hiện là MOCK (chưa có key Goong — xem
/// `backend/app/routers/system.py`): autocomplete trả gợi ý từ bảng places
/// nếu có, không thì 3 gợi ý mẫu Hà Nội; geocode trả tọa độ mặc định Hà Nội.
/// DTO chịu được field thiếu/null vì mọi shape đều là SUY LUẬN.
class GoongSuggestion {
  const GoongSuggestion({
    required this.placeId,
    required this.name,
    this.address = '',
    this.lat,
    this.lng,
  });

  factory GoongSuggestion.fromJson(Map<String, dynamic> json) =>
      GoongSuggestion(
        placeId: (json['placeId'] as Object?)?.toString() ?? '',
        name: (json['name'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );

  final String placeId;
  final String name;
  final String address;
  final double? lat;
  final double? lng;
}

/// Kết quả geocode từ Goong proxy (MOCK — xem ghi chú trên).
class GoongGeocodeResult {
  const GoongGeocodeResult({required this.lat, required this.lng, this.note});

  factory GoongGeocodeResult.fromJson(Map<String, dynamic> json) =>
      GoongGeocodeResult(
        lat: (json['lat'] as num?)?.toDouble() ?? 21.0278,
        lng: (json['lng'] as num?)?.toDouble() ?? 105.8342,
        note: json['note'] as String?,
      );

  final double lat;
  final double lng;

  /// Ghi chú của server, ví dụ "MOCK — tọa độ mặc định Hà Nội".
  final String? note;
}
