import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/route_repository.dart';

/// Tham số load lộ trình ngày: (tripId, day).
typedef DayRouteKey = ({String tripId, int day});

class DayRouteState {
  const DayRouteState({this.route, this.isLoading = false, this.error});

  final DayRoute? route;
  final bool isLoading;
  final String? error;

  DayRouteState copyWith({
    DayRoute? route,
    bool? isLoading,
    String? error,
  }) => DayRouteState(
    route: route ?? this.route,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class DayRouteNotifier extends Notifier<DayRouteState> {
  DayRouteNotifier(this._key);

  final DayRouteKey _key;

  @override
  DayRouteState build() {
    Future.microtask(() => load(_key));
    return const DayRouteState(isLoading: true);
  }

  Future<void> load(DayRouteKey key) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final route = await ref
          .read(routeRepositoryProvider)
          .getDayRoute(tripId: key.tripId, day: key.day);
      state = state.copyWith(route: route, isLoading: false);
    } catch (e) {
      // Demo chạy bằng mock, không cần backend: remote lỗi/mất mạng thì
      // fallback sang MockRouteRepository để bản đồ vẫn vẽ được lộ trình
      // Huế thay vì hiện lỗi đỏ. Giữ remote-first khi backend chạy được.
      // Mock không throw nên fallback này chỉ lỗi khi có lỗi lập trình.
      try {
        final fallback = await MockRouteRepository().getDayRoute(
          tripId: key.tripId,
          day: key.day,
        );
        state = state.copyWith(route: fallback, isLoading: false, error: null);
      } catch (_) {
        state = state.copyWith(
          isLoading: false,
          error: 'Không tải được lộ trình ngày: $e',
        );
      }
    }
  }
}

final dayRouteProvider =
    NotifierProvider.family<DayRouteNotifier, DayRouteState, DayRouteKey>(
      (key) => DayRouteNotifier(key),
    );
