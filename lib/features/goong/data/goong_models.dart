/// Gợi ý địa điểm từ Goong proxy.
///
/// Khi chưa cấu hình key Goong, backend `/v1/api/goong/*` trả gợi ý
/// mẫu: autocomplete lấy từ bảng places nếu có, không thì 3 gợi ý mẫu
/// Hà Nội; geocode trả tọa độ mặc định Hà Nội.
/// DTO chịu được field thiếu/null.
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
