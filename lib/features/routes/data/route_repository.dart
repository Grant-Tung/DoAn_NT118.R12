import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';

/// 1 điểm dừng trong lộ trình ngày — khớp `RouteStopOut` backend
/// (`GET /v1/api/routes/day?tripId=...&day=...`).
class RouteStop {
  const RouteStop({
    required this.id,
    required this.tripId,
    this.placeId,
    required this.name,
    required this.dayIndex,
    required this.orderIndex,
    this.startTime,
    this.priceMinor,
    this.note,
    this.lat,
    this.lng,
  });

  final String id;
  final String tripId;
  final String? placeId;
  final String name;
  final int dayIndex;
  final int orderIndex;
  final String? startTime;
  final int? priceMinor;
  final String? note;
  final double? lat;
  final double? lng;

  factory RouteStop.fromJson(Map<String, dynamic> json) => RouteStop(
    id: json['id'] as String? ?? '',
    tripId: json['tripId'] as String? ?? '',
    placeId: json['placeId'] as String?,
    name: json['name'] as String? ?? '',
    dayIndex: (json['dayIndex'] as num?)?.toInt() ?? 1,
    orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
    startTime: json['startTime'] as String?,
    priceMinor: (json['priceMinor'] as num?)?.toInt(),
    note: json['note'] as String?,
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
  );

  bool get hasCoords => lat != null && lng != null;
}

/// Lộ trình 1 ngày trong trip — khớp `RouteDayOut`.
///
/// GIỚI HẠN backend (ghi rõ): server CHƯA có routing thật nên
/// `polyline` luôn `[]` kèm meta note "chưa có routing thật — polyline
/// trống, chỉ trả thứ tự điểm dừng". Client nối các điểm dừng theo
/// `orderIndex` bằng đoạn thẳng (xem `DayRouteOverlay`).
class DayRoute {
  const DayRoute({
    required this.tripId,
    required this.day,
    this.stops = const [],
    this.polyline = const [],
  });

  final String tripId;
  final int day;
  final List<RouteStop> stops;

  /// Polyline từ server (hiện luôn rỗng — chưa có routing thật).
  final List<List<double>> polyline;

  factory DayRoute.fromJson(Map<String, dynamic> json) {
    List<RouteStop> stops = const [];
    final rawStops = json['stops'];
    if (rawStops is List) {
      stops = rawStops
          .whereType<Map<String, dynamic>>()
          .map(RouteStop.fromJson)
          .toList();
    }
    List<List<double>> polyline = const [];
    final rawPoly = json['polyline'];
    if (rawPoly is List) {
      polyline = rawPoly
          .whereType<List>()
          .map(
            (p) => p
                .whereType<num>()
                .map((n) => n.toDouble())
                .toList(),
          )
          .where((p) => p.length >= 2)
          .toList();
    }
    return DayRoute(
      tripId: json['tripId'] as String? ?? '',
      day: (json['day'] as num?)?.toInt() ?? 1,
      stops: stops,
      polyline: polyline,
    );
  }

  /// Các điểm dừng có tọa độ, xếp theo thứ tự lộ trình.
  List<RouteStop> get orderedStops {
    final list = stops.where((s) => s.hasCoords).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    return list;
  }
}

abstract interface class RouteRepository {
  /// Lộ trình 1 ngày: `GET /v1/api/routes/day?tripId={id}&day={n}`.
  Future<DayRoute> getDayRoute({required String tripId, required int day});
}

/// Mock lộ trình ngày cho demo (không cần backend).
///
/// Chỉ trip Huế chính (`trip_hue_2026`, "Huế 3N2D 2026") có stops thật —
/// tên + giờ khớp activities mock trong `MockTripRepository`, tọa độ thật
/// đã xác minh (xem ghi chú từng điểm). Trip khác Huế giữ route rỗng
/// như cũ. Ngày 2/3 của trip Huế chỉ có 1 điểm trong mock trip nên
/// `orderedStops` chỉ có 1 điểm — màn bản đồ hiện câu trung tính
/// "chưa đủ điểm có tọa độ", không phải lỗi.
class MockRouteRepository implements RouteRepository {
  static const String hueTripId = 'trip_hue_2026';

  /// Lộ trình mẫu trip Huế theo ngày (khớp mock trip, `dayIndex`).
  static const Map<int, List<RouteStop>> _hueDayStops = {
    1: [
      // Sân bay Phú Bài (HUI) — Wikipedia: 16.40167, 107.70278.
      RouteStop(
        id: 'hue_d1_01',
        tripId: hueTripId,
        name: 'Cảng hàng không Quốc tế Phú Bài',
        dayIndex: 1,
        orderIndex: 0,
        startTime: '05:30',
        lat: 16.4017,
        lng: 107.7028,
      ),
      // Quán Hương – Bèo Nậm Lọc, 31/177 Phan Đình Phùng — Instagram
      // place data: 16.457656, 107.597266.
      RouteStop(
        id: 'hue_d1_02',
        tripId: hueTripId,
        name: 'Quán Hương – Bèo Nậm Lọc',
        dayIndex: 1,
        orderIndex: 1,
        startTime: '08:30',
        lat: 16.4577,
        lng: 107.5973,
      ),
      // Cung An Định, 179 Phan Đình Phùng — Mapcarta/OSM:
      // 16.45663, 107.59831.
      RouteStop(
        id: 'hue_d1_03',
        tripId: hueTripId,
        name: 'Cung An Định',
        dayIndex: 1,
        orderIndex: 2,
        startTime: '09:00',
        lat: 16.4566,
        lng: 107.5983,
      ),
      // Lăng vua Tự Đức — 16.4316, 107.5666.
      RouteStop(
        id: 'hue_d1_04',
        tripId: hueTripId,
        name: 'Lăng vua Tự Đức',
        dayIndex: 1,
        orderIndex: 3,
        startTime: '10:00',
        lat: 16.4316,
        lng: 107.5666,
      ),
      // Meliá Vinpearl Hue, 50A Hùng Vương — OpenStreetMap:
      // 16.463231, 107.5941414.
      RouteStop(
        id: 'hue_d1_05',
        tripId: hueTripId,
        name: 'Meliá Vinpearl Hue',
        dayIndex: 1,
        orderIndex: 4,
        startTime: '14:00',
        lat: 16.4632,
        lng: 107.5941,
      ),
      // Chùa Thiên Mụ — 16.4533, 107.5543.
      RouteStop(
        id: 'hue_d1_06',
        tripId: hueTripId,
        name: 'Chùa Thiên Mụ',
        dayIndex: 1,
        orderIndex: 5,
        startTime: '17:00',
        lat: 16.4533,
        lng: 107.5543,
      ),
    ],
    2: [
      // Đại Nội Huế — 16.4695, 107.5777.
      RouteStop(
        id: 'hue_d2_01',
        tripId: hueTripId,
        name: 'Đại Nội Huế',
        dayIndex: 2,
        orderIndex: 0,
        startTime: '08:00',
        lat: 16.4695,
        lng: 107.5777,
      ),
    ],
    3: [
      // Chợ Đông Ba, 2 Trần Hưng Đạo — 16.472679, 107.588413.
      RouteStop(
        id: 'hue_d3_01',
        tripId: hueTripId,
        name: 'Chợ Đông Ba mua quà',
        dayIndex: 3,
        orderIndex: 0,
        startTime: '09:30',
        lat: 16.4727,
        lng: 107.5884,
      ),
    ],
  };

  @override
  Future<DayRoute> getDayRoute({
    required String tripId,
    required int day,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final stops = tripId == hueTripId ? _hueDayStops[day] : null;
    return DayRoute(tripId: tripId, day: day, stops: stops ?? const []);
  }
}

class RemoteRouteRepository implements RouteRepository {
  RemoteRouteRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<DayRoute> getDayRoute({
    required String tripId,
    required int day,
  }) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.routesDay,
      queryParameters: {'tripId': tripId, 'day': day},
    );
    return DayRoute.fromJson(res.data ?? const {});
  }
}

final routeRepositoryProvider = Provider<RouteRepository>((ref) {
  if (EnvConfig.useMock) return MockRouteRepository();
  return RemoteRouteRepository(ref.watch(dioClientProvider));
});
