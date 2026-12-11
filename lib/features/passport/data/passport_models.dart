/// Model Hộ chiếu (Passport) — khớp shape backend
/// (`GET /v1/api/passport`, `/timeline`, `/map`, `/locations-map`,
/// `/users/{id}` — xem `backend/app/routers/money.py`).
///
/// Remote lấy số liệu từ server. Bản demo offline dùng dữ liệu mẫu
/// nhất quán với Profile (Công Tùng @congtung.di, 14 tỉnh đã đi) —
/// xem `passport_repository.dart`. TUYỆT ĐỐI KHÔNG dùng số 18/34 từ
/// ảnh marketing cũ.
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
    this.tripTitle,
    this.lat,
    this.lng,
    this.visitedAt,
  });

  final String? ward;
  final String? province;
  final String? placeName;

  /// Tên chuyến đi (vd 'Săn mây Sa Pa'); server cũ có thể không trả.
  final String? tripTitle;
  final double? lat;
  final double? lng;
  final DateTime? visitedAt;

  factory PassportTimelineItem.fromJson(Map<String, dynamic> json) =>
      PassportTimelineItem(
        ward: json['ward'] as String?,
        province: json['province'] as String?,
        placeName: json['placeName'] as String?,
        tripTitle: (json['tripTitle'] ?? json['title']) as String?,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        visitedAt: json['visitedAt'] is String
            ? DateTime.tryParse(json['visitedAt'] as String)
            : null,
      );

  /// Tên hiển thị: ưu tiên tên chuyến, rồi địa điểm, phường/xã, tỉnh.
  String get displayName =>
      tripTitle ?? placeName ?? ward ?? province ?? 'Địa điểm đã đến';

  /// Dòng địa điểm dưới tên chuyến (vd 'Sa Pa · Lào Cai').
  String get locationLabel => [
    if (placeName != null && placeName != tripTitle) placeName,
    if (ward != null) ward,
    if (province != null) province,
  ].join(' · ');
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

/// Ba miền của Việt Nam, dùng cho thẻ thống kê hộ chiếu.
enum VietnamRegion {
  north('Miền Bắc'),
  central('Miền Trung'),
  south('Miền Nam');

  const VietnamRegion(this.label);
  final String label;
}

/// Một tỉnh/thành đã đến, kèm miền và tọa độ tỉnh lỵ thật để ghim
/// lên bản đồ (không vẽ SVG ranh giới tỉnh).
class VisitedProvince {
  const VisitedProvince({
    required this.name,
    required this.region,
    required this.lat,
    required this.lng,
    this.coastal = false,
    this.mekongDelta = false,
  });

  final String name;
  final VietnamRegion region;

  /// Tọa độ tỉnh lỵ (vd Quảng Nam -> Tam Kỳ, Lâm Đồng -> Đà Lạt).
  final double lat;
  final double lng;

  /// Tỉnh ven biển (cho huy hiệu "Biển xanh").
  final bool coastal;

  /// Tỉnh thuộc Đồng bằng sông Cửu Long (cho huy hiệu miền Tây).
  final bool mekongDelta;
}

/// Catalog các tỉnh demo đã đi: 14 tỉnh = 5 Bắc + 6 Trung + 3 Nam,
/// khớp `provinceCount: 14` của Profile Công Tùng @congtung.di.
/// Remote trả tên tỉnh thì tra catalog này để lấy miền/tọa độ;
/// tỉnh ngoài catalog vẫn hiện trong lưới ảnh nhưng không có ghim.
const List<VisitedProvince> visitedProvinceCatalog = [
  // Miền Bắc (5)
  VisitedProvince(
    name: 'Hà Nội',
    region: VietnamRegion.north,
    lat: 21.0285,
    lng: 105.8542,
  ),
  VisitedProvince(
    name: 'Quảng Ninh',
    region: VietnamRegion.north,
    lat: 20.9599,
    lng: 107.0425,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Lào Cai',
    region: VietnamRegion.north,
    lat: 22.4856,
    lng: 103.9707,
  ),
  VisitedProvince(
    name: 'Hà Giang',
    region: VietnamRegion.north,
    lat: 22.8233,
    lng: 104.9836,
  ),
  VisitedProvince(
    name: 'Ninh Bình',
    region: VietnamRegion.north,
    lat: 20.2506,
    lng: 105.9745,
    coastal: true,
  ),
  // Miền Trung (6)
  VisitedProvince(
    name: 'Huế',
    region: VietnamRegion.central,
    lat: 16.4637,
    lng: 107.5909,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Đà Nẵng',
    region: VietnamRegion.central,
    lat: 16.0544,
    lng: 108.2022,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Quảng Nam',
    region: VietnamRegion.central,
    lat: 15.5736,
    lng: 108.4740,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Bình Định',
    region: VietnamRegion.central,
    lat: 13.7765,
    lng: 109.2237,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Khánh Hòa',
    region: VietnamRegion.central,
    lat: 12.2388,
    lng: 109.1967,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Lâm Đồng',
    region: VietnamRegion.central,
    lat: 11.9404,
    lng: 108.4583,
  ),
  // Miền Nam (3)
  VisitedProvince(
    name: 'TP. Hồ Chí Minh',
    region: VietnamRegion.south,
    lat: 10.7769,
    lng: 106.7009,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Bà Rịa - Vũng Tàu',
    region: VietnamRegion.south,
    lat: 10.3460,
    lng: 107.0843,
    coastal: true,
  ),
  VisitedProvince(
    name: 'Cần Thơ',
    region: VietnamRegion.south,
    lat: 10.0452,
    lng: 105.7469,
    mekongDelta: true,
  ),
];

/// Tra tỉnh trong catalog theo tên (không phân biệt hoa/thường,
/// chấp nhận 'Thừa Thiên Huế'/'Sài Gòn' là bí danh của Huế/TP.HCM).
VisitedProvince? visitedProvinceByName(String name) {
  final key = name.trim().toLowerCase();
  const aliases = {
    'thừa thiên huế': 'huế',
    'sài gòn': 'tp. hồ chí minh',
    'hồ chí minh': 'tp. hồ chí minh',
    'vũng tàu': 'bà rịa - vũng tàu',
  };
  final normalized = aliases[key] ?? key;
  for (final province in visitedProvinceCatalog) {
    if (province.name.toLowerCase() == normalized) return province;
  }
  return null;
}

/// Các tỉnh đã đến tra được trong catalog (có miền + tọa độ), giữ
/// thứ tự như danh sách tên đầu vào, bỏ trùng.
List<VisitedProvince> resolveVisitedProvinces(List<String> names) {
  final seen = <String>{};
  final result = <VisitedProvince>[];
  for (final name in names) {
    final province = visitedProvinceByName(name);
    if (province != null && seen.add(province.name)) result.add(province);
  }
  return result;
}

/// Số tỉnh đã đi theo từng miền (đủ 3 miền, miền chưa đi = 0).
Map<VietnamRegion, int> regionCounts(List<VisitedProvince> provinces) => {
  for (final region in VietnamRegion.values)
    region: provinces.where((p) => p.region == region).length,
};

/// Một huy hiệu thành tích trong lưới 12 huy hiệu của hộ chiếu.
class PassportBadge {
  const PassportBadge({
    required this.id,
    required this.title,
    required this.condition,
    required this.unlocked,
    required this.progressLabel,
  });

  final String id;
  final String title;

  /// Điều kiện mở khóa, hiện dưới huy hiệu chưa mở.
  final String condition;
  final bool unlocked;

  /// Tiến độ hiện tại, vd '5/3 tỉnh' hoặc '12/30 tem'.
  final String progressLabel;
}

/// 12 huy hiệu, trạng thái mở khóa TÍNH từ dữ liệu hộ chiếu thật
/// (số tỉnh theo miền, tỉnh ven biển, số tem) — không hardcode
/// mở/khóa. Với dữ liệu demo 14 tỉnh/12 tem: mở 9, khóa 3.
List<PassportBadge> passportBadges({
  required List<VisitedProvince> provinces,
  required int stamps,
}) {
  final counts = regionCounts(provinces);
  final north = counts[VietnamRegion.north]!;
  final central = counts[VietnamRegion.central]!;
  final south = counts[VietnamRegion.south]!;
  final total = provinces.length;
  final coastal = provinces.where((p) => p.coastal).length;
  final mekong = provinces.where((p) => p.mekongDelta).length;
  final names = provinces.map((p) => p.name).toSet();
  final mountainNorth =
      (names.contains('Lào Cai') ? 1 : 0) +
      (names.contains('Hà Giang') ? 1 : 0);

  PassportBadge badge(
    String id,
    String title,
    String condition,
    int current,
    int target,
    String unit,
  ) => PassportBadge(
    id: id,
    title: title,
    condition: condition,
    unlocked: current >= target,
    progressLabel: '$current/$target $unit',
  );

  return [
    badge('first_step', 'Khởi hành', 'Đi tỉnh đầu tiên', total, 1, 'tỉnh'),
    badge(
      'north_3',
      'Dấu chân miền Bắc',
      'Đi 3 tỉnh miền Bắc',
      north,
      3,
      'tỉnh',
    ),
    badge(
      'central_3',
      'Dấu chân miền Trung',
      'Đi 3 tỉnh miền Trung',
      central,
      3,
      'tỉnh',
    ),
    badge(
      'south_3',
      'Dấu chân miền Nam',
      'Đi 3 tỉnh miền Nam',
      south,
      3,
      'tỉnh',
    ),
    badge(
      'three_regions',
      'Ba miền hội tụ',
      'Đi cả 3 miền Bắc, Trung, Nam',
      counts.values.where((c) => c > 0).length,
      3,
      'miền',
    ),
    badge(
      'provinces_10',
      'Chinh phục 10 tỉnh',
      'Đi 10 tỉnh',
      total,
      10,
      'tỉnh',
    ),
    badge(
      'central_5',
      'Duyên hải miền Trung',
      'Đi 5 tỉnh miền Trung',
      central,
      5,
      'tỉnh',
    ),
    badge(
      'mountain_north',
      'Đỉnh núi phía Bắc',
      'Đến Lào Cai và Hà Giang',
      mountainNorth,
      2,
      'tỉnh',
    ),
    badge('coastal_4', 'Biển xanh', 'Đến 4 tỉnh ven biển', coastal, 4, 'tỉnh'),
    badge('provinces_20', 'Nửa Việt Nam', 'Đi 20 tỉnh', total, 20, 'tỉnh'),
    badge(
      'mekong_3',
      'Miền Tây sông nước',
      'Đi 3 tỉnh miền Tây',
      mekong,
      3,
      'tỉnh',
    ),
    badge(
      'stamps_30',
      'Nhà sưu tầm tem',
      'Thu thập 30 tem check-in',
      stamps,
      30,
      'tem',
    ),
  ];
}
