import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/explore/application/explore_provider.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';
import 'package:travelplanner/features/explore/data/explore_repository.dart';

/// Repo luôn throw — mô phỏng backend PC tắt / mất mạng.
class _ThrowingExploreRepository implements ExploreRepository {
  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) =>
      throw Exception('backend unreachable');

  @override
  Future<List<FoodItem>> getFoods({String? city}) =>
      throw Exception('backend unreachable');

  @override
  Future<CityWeather> getWeather(String city) =>
      throw Exception('backend unreachable');

  @override
  Future<List<CityStoryGroup>> getCityStories() =>
      throw Exception('backend unreachable');

  @override
  Future<List<FriendMapPin>> getFriendPins() =>
      throw Exception('backend unreachable');

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) => throw Exception('backend unreachable');
}

/// Repo trả về rỗng — mô phỏng backend chạy nhưng DB trống.
class _EmptyExploreRepository implements ExploreRepository {
  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async =>
      const [];

  @override
  Future<List<FoodItem>> getFoods({String? city}) async => const [];

  @override
  Future<CityWeather> getWeather(String city) async =>
      CityWeather(city: city, tempC: 0, feelsLikeC: 0, condition: '', humidity: 0, windKmh: 0, aqiLabel: '');

  @override
  Future<List<CityStoryGroup>> getCityStories() async => const [];

  @override
  Future<List<FriendMapPin>> getFriendPins() async => const [];

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async => !currentlySaved;
}

/// Repo remote chạy tốt — dữ liệu khác hẳn mock, để kiểm chứng
/// remote đứng đầu danh sách và MockCatalog chỉ bổ sung phía sau
/// (không fallback toàn bộ khi remote trả dữ liệu).
class _RemoteOkExploreRepository implements ExploreRepository {
  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async =>
      const [
        PlaceSummary(
          id: 'remote_1',
          name: 'Remote Place',
          city: 'Hà Nội',
          category: 'Tham quan',
          address: 'remote',
          rating: 5,
          reviewCount: 1,
          lat: 0,
          lng: 0,
          openHours: 'Cả ngày',
          description: 'remote',
          accentColor: Colors.blue,
        ),
      ];

  @override
  Future<List<FoodItem>> getFoods({String? city}) async => const [
    FoodItem(
      id: 'remote_f1',
      name: 'Remote Food',
      city: 'Hà Nội',
      placeName: 'remote',
      rating: 5,
      reviewCount: 1,
      ingredients: ['x'],
      howToEat: 'ăn',
      regionalVariant: 'remote',
      accentColor: Colors.blue,
      // Merge bỏ món remote thiếu tọa độ (lat/lng = 0) nên fixture
      // remote chạy tốt phải có tọa độ thật như dữ liệu server đủ.
      lat: 21.0285,
      lng: 105.8542,
    ),
  ];

  @override
  Future<CityWeather> getWeather(String city) async => CityWeather(
    city: city,
    tempC: 30,
    feelsLikeC: 31,
    condition: 'Nắng',
    humidity: 50,
    windKmh: 5,
    aqiLabel: 'Tốt',
  );

  @override
  Future<List<CityStoryGroup>> getCityStories() async => const [];

  @override
  Future<List<FriendMapPin>> getFriendPins() async => const [];

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async => !currentlySaved;
}

ProviderContainer _containerWith(ExploreRepository repo) {
  final container = ProviderContainer(
    overrides: [exploreRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('ExploreNotifier mock fallback (backend tắt / trả rỗng)', () {
    test('repo luôn throw -> load() fallback sang mock Hà Nội', () async {
      final container = _containerWith(_ThrowingExploreRepository());
      final notifier = container.read(exploreProvider.notifier);
      await notifier.load();

      final state = container.read(exploreProvider);
      expect(state.isLoading, isFalse);
      // Mock có 4 place Hà Nội.
      final hanoi = state.places.where((p) => p.city == 'Hà Nội').toList();
      expect(hanoi.length, greaterThanOrEqualTo(4));
      expect(
        state.places.map((p) => p.id),
        containsAll(['p_hanoi_1', 'p_hanoi_2', 'p_hanoi_3', 'p_hanoi_4']),
      );
      expect(state.foods, isNotEmpty);
      expect(state.weather, isNotNull);
      expect(state.weather!.city, 'Hà Nội');
    });

    test('repo trả rỗng -> load() cũng fallback sang mock', () async {
      final container = _containerWith(_EmptyExploreRepository());
      final notifier = container.read(exploreProvider.notifier);
      await notifier.load();

      final state = container.read(exploreProvider);
      expect(state.isLoading, isFalse);
      expect(
        state.places.where((p) => p.city == 'Hà Nội').length,
        greaterThanOrEqualTo(4),
      );
      expect(state.foods, isNotEmpty);
    });

    test('repo chạy tốt -> remote đứng đầu, MockCatalog bổ sung phía sau',
        () async {
      final container = _containerWith(_RemoteOkExploreRepository());
      final notifier = container.read(exploreProvider.notifier);
      await notifier.load();

      final state = container.read(exploreProvider);
      expect(state.isLoading, isFalse);
      // ExploreNotifier cố ý trộn: remote trước, catalog Hà Nội nối sau
      // (khử trùng theo id/tên) để bản đồ/chip lọc luôn đủ gợi ý.
      expect(state.places.first.id, 'remote_1');
      expect(state.places.length, greaterThan(1));
      expect(
        state.places.skip(1).map((p) => p.id),
        containsAll(['p_hanoi_1', 'p_hanoi_2', 'p_hanoi_3', 'p_hanoi_4']),
      );
      expect(state.foods.first.id, 'remote_f1');
      expect(state.foods.length, greaterThan(1));
      expect(
        state.foods.skip(1).map((f) => f.id),
        isNot(contains('remote_f1')),
      );
      expect(state.weather!.tempC, 30);
    });

    test('selectCity khi backend tắt -> fallback mock theo thành phố mới',
        () async {
      final container = _containerWith(_ThrowingExploreRepository());
      final notifier = container.read(exploreProvider.notifier);
      await notifier.selectCity('Đà Lạt');

      final state = container.read(exploreProvider);
      expect(state.selectedCity, 'Đà Lạt');
      expect(state.isLoading, isFalse);
      expect(state.places, isNotEmpty);
      expect(state.places.every((p) => p.city == 'Đà Lạt'), isTrue);
      expect(state.foods, isNotEmpty);
    });

    test('setSearchQuery khi backend tắt -> fallback mock lọc theo query',
        () async {
      final container = _containerWith(_ThrowingExploreRepository());
      final notifier = container.read(exploreProvider.notifier);
      await notifier.load();
      await notifier.setSearchQuery('Hồ Hoàn');

      final state = container.read(exploreProvider);
      expect(state.places, isNotEmpty);
      expect(state.places.map((p) => p.id), contains('p_hanoi_1'));
    });
  });
}
