import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../routes/data/route_repository.dart';

/// Overlay polyline nối các điểm dừng trong 1 ngày trên bản đồ
/// (`flutter_map`).
///
/// WIRING (chưa áp dụng — `lib/features/map/presentation/map_screen.dart`
/// thuộc agent khác):
///   1. Trong `_MapScreenState.build`, sau `MarkerLayer(...)` (dòng ~101),
///      thêm vào danh sách `children` của `FlutterMap`:
///        ```dart
///        // §7.1 /routes/day: polyline lộ trình ngày (chỉ khi đang xem
///        // chi tiết 1 trip + 1 ngày cụ thể).
///        if (_dayRoute != null)
///          DayRouteOverlay(route: _dayRoute!),
///        ```
///   2. Lấy `_dayRoute` bằng:
///        ```dart
///        final dayRoute = ref.watch(
///          dayRouteProvider((tripId: tripId, day: dayIndex)),
///        ).route;
///        ```
///      (`tripId`/`dayIndex` lấy từ trip đang mở — MapScreen hiện chưa
///      giữ 2 giá trị này, cần thêm state khi gắn overlay.)
///
/// GIỚI HẠN: backend chưa có routing thật nên `route.polyline` luôn
/// rỗng — overlay nối thẳng các điểm theo `orderIndex` (đường chim bay)
/// và hiển thị ghi chú đó, KHÔNG giả vờ là đường đi thật theo đường bộ.
class DayRouteOverlay extends StatelessWidget {
  const DayRouteOverlay({super.key, required this.route, this.color});

  final DayRoute route;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final stops = route.orderedStops;
    if (stops.length < 2) return const SizedBox.shrink();
    final points = stops.map((s) => LatLng(s.lat!, s.lng!)).toList();
    // Polyline server (nếu sau này có routing thật) ưu tiên hơn nối thẳng.
    final polylinePoints = route.polyline.length >= 2
        ? route.polyline.map((p) => LatLng(p[0], p[1])).toList()
        : points;
    final lineColor = color ?? const Color(0xFFFF3B6B);

    return Stack(
      children: [
        PolylineLayer(
          polylines: [
            Polyline(
              points: polylinePoints,
              color: lineColor,
              strokeWidth: 4,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (var i = 0; i < stops.length; i++)
              Marker(
                point: points[i],
                width: 30,
                height: 30,
                child: Container(
                  decoration: BoxDecoration(
                    color: lineColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        // Ghi chú khi chỉ nối thẳng (chưa có routing thật).
        if (route.polyline.length < 2)
          const Positioned(
            left: 12,
            bottom: 12,
            child: _StraightLineNote(),
          ),
      ],
    );
  }
}

class _StraightLineNote extends StatelessWidget {
  const _StraightLineNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Text(
        'Lộ trình nối thẳng các điểm (chưa có đường đi thật)',
        style: TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }
}
