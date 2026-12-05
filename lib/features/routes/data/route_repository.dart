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

class MockRouteRepository implements RouteRepository {
  @override
  Future<DayRoute> getDayRoute({
    required String tripId,
    required int day,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return DayRoute(tripId: tripId, day: day);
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
