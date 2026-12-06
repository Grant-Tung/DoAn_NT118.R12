import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/features/routes/application/route_provider.dart';
import 'package:goroute_fe/features/routes/data/route_repository.dart';

/// Chunk 3 — DayRoute lỗi đỏ trên bản đồ:
/// (1) MockRouteRepository trả lộ trình Huế có stops thật;
/// (2) DayRouteNotifier fallback sang mock khi repo chính (remote) throw,
///     nên state.error luôn null sau fallback và bản đồ không còn lỗi đỏ;
/// (3) trip khác Huế giữ route rỗng, không error.
void main() {
  group('MockRouteRepository — lộ trình Huế có stops thật', () {
    test('Huế ngày 1: 6 stops có tọa độ, đúng thứ tự mock trip', () async {
      final route = await MockRouteRepository().getDayRoute(
        tripId: 'trip_hue_2026',
        day: 1,
      );
      expect(route.tripId, 'trip_hue_2026');
      expect(route.day, 1);
      final ordered = route.orderedStops;
      expect(ordered.length, 6);
      expect(
        ordered.map((s) => s.name).toList(),
        [
          'Cảng hàng không Quốc tế Phú Bài',
          'Quán Hương – Bèo Nậm Lọc',
          'Cung An Định',
          'Lăng vua Tự Đức',
          'Meliá Vinpearl Hue',
          'Chùa Thiên Mụ',
        ],
      );
      expect(ordered.map((s) => s.orderIndex).toList(), [0, 1, 2, 3, 4, 5]);
      expect(ordered.first.startTime, '05:30');
      expect(ordered.last.startTime, '17:00');
      for (final s in ordered) {
        expect(s.hasCoords, isTrue, reason: '${s.name} phải có tọa độ');
        expect(s.lat, inInclusiveRange(16.3, 16.6));
        expect(s.lng, inInclusiveRange(107.4, 107.8));
      }
    });

    test('Huế ngày 2: Đại Nội; ngày 3: Chợ Đông Ba', () async {
      final repo = MockRouteRepository();
      final d2 = await repo.getDayRoute(tripId: 'trip_hue_2026', day: 2);
      expect(d2.orderedStops.map((s) => s.name).toList(), ['Đại Nội Huế']);
      expect(d2.orderedStops.single.lat, 16.4695);
      expect(d2.orderedStops.single.lng, 107.5777);
      final d3 = await repo.getDayRoute(tripId: 'trip_hue_2026', day: 3);
      expect(
        d3.orderedStops.map((s) => s.name).toList(),
        ['Chợ Đông Ba mua quà'],
      );
      expect(d3.orderedStops.single.lat, 16.4727);
      expect(d3.orderedStops.single.lng, 107.5884);
    });

    test('trip khác Huế: route rỗng, không error', () async {
      final route = await MockRouteRepository().getDayRoute(
        tripId: 't9',
        day: 3,
      );
      expect(route.tripId, 't9');
      expect(route.day, 3);
      expect(route.stops, isEmpty);
      expect(route.orderedStops, isEmpty);
    });
  });

  group('DayRouteNotifier — fallback mock khi repo chính throw', () {
    Future<DayRouteState> loadState(String tripId, int day) async {
      final container = ProviderContainer(
        overrides: [
          routeRepositoryProvider.overrideWithValue(
            _ThrowingRouteRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final key = (tripId: tripId, day: day);
      // build() tự gọi load() qua microtask; chờ repo throw + fallback
      // mock (delay 120ms).
      container.read(dayRouteProvider(key));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return container.read(dayRouteProvider(key));
    }

    test('repo throw + Huế ngày 1 → error null, route 6 stops', () async {
      final state = await loadState('trip_hue_2026', 1);
      expect(state.isLoading, isFalse);
      expect(state.error, isNull);
      expect(state.route, isNotNull);
      expect(state.route!.orderedStops.length, 6);
    });

    test('repo throw + trip khác Huế → error null, route rỗng', () async {
      final state = await loadState('other-trip', 1);
      expect(state.isLoading, isFalse);
      expect(state.error, isNull);
      expect(state.route, isNotNull);
      expect(state.route!.orderedStops, isEmpty);
    });
  });
}

/// Repo luôn throw — mô phỏng remote/backend down (demo không có backend).
class _ThrowingRouteRepository implements RouteRepository {
  @override
  Future<DayRoute> getDayRoute({
    required String tripId,
    required int day,
  }) async {
    throw Exception('backend down');
  }
}
