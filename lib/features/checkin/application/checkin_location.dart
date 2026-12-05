import 'dart:math' as math;

/// Xác thực vị trí khi check-in (mục 4.6 đặc tả: "Sao thưởng theo mức
/// xác thực, tối đa 50 sao/ngày").
///
/// Server chỉ nhận cờ `locationVerified` trong body `POST /checkins`
/// (không nhận tọa độ, không tự đo khoảng cách), nên việc đo khoảng
/// cách tới địa điểm làm ở client trước khi gửi check-in.
///
/// BÁN KÍNH TỰ QUYẾT: đặc tả chỉ ghi "xác thực vị trí" mà không nêu
/// khoảng cách — lấy 500m (bán kính "đang ở gần địa điểm" thường dùng).
/// Chưa xác thực vẫn check-in được, chỉ thưởng ít sao hơn theo bảng
/// server (`services_stars.checkin_stars_for`: camera+xác thực=5,
/// camera=3, thư viện+xác thực=2, thư viện=1).
const kCheckinVerifyRadiusM = 500.0;

/// Khoảng cách haversine (mét) giữa 2 tọa độ WGS84 — hàm thuần để test
/// được không cần GPS thật.
double haversineMeters(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
) {
  const earthRadiusM = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180;
  final dLng = (lng2 - lng1) * math.pi / 180;
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180) *
          math.cos(lat2 * math.pi / 180) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusM * c;
}

/// true khi vị trí user nằm trong [radiusM] quanh địa điểm.
bool isWithinCheckinRadius({
  required double userLat,
  required double userLng,
  required double placeLat,
  required double placeLng,
  double radiusM = kCheckinVerifyRadiusM,
}) =>
    haversineMeters(userLat, userLng, placeLat, placeLng) <= radiusM;

/// Nhãn khoảng cách ngắn để hiển thị (vd "cách ~120m", "cách ~1,2km").
String formatCheckinDistance(double meters) {
  if (meters < 1000) return 'cách ~${meters.round()}m';
  final km = meters / 1000;
  return 'cách ~${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 1).replaceAll('.', ',')}km';
}
