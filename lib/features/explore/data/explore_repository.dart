import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/offline/offline_cache.dart';
import 'explore_models.dart';
import 'mock_catalog.dart';

abstract interface class ExploreRepository {
  Future<List<PlaceSummary>> getPlaces({String? city, String? query});
  Future<bool> toggleSavePlace(String placeId, {required bool currentlySaved});
  Future<List<FoodItem>> getFoods({String? city});
  Future<CityWeather> getWeather(String city);
  Future<List<CityStoryGroup>> getCityStories();
  Future<List<FriendMapPin>> getFriendPins();
}

class MockExploreRepository implements ExploreRepository {
  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    return MockCatalog.places.where((p) {
      final matchCity = city == null || city == 'Tất cả' || p.city == city;
      final q = query?.trim().toLowerCase() ?? '';
      final matchQ =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          (p.originalName?.toLowerCase().contains(q) ?? false) ||
          p.address.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
      return matchCity && matchQ;
    }).toList();
  }

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async => !currentlySaved;

  @override
  Future<List<FoodItem>> getFoods({String? city}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (city == null || city == 'Tất cả') return MockCatalog.foods;
    final filtered = MockCatalog.foodsByCity(city);
    return filtered.isEmpty ? MockCatalog.foods : filtered;
  }

  @override
  Future<CityWeather> getWeather(String city) async {
    return switch (city) {
      'Đà Lạt' => const CityWeather(
        city: 'Đà Lạt',
        tempC: 18,
        feelsLikeC: 17,
        condition: 'Se lạnh, nhiều mây',
        humidity: 82,
        windKmh: 11,
        aqiLabel: 'Tốt (AQI 22)',
      ),
      'Huế' => const CityWeather(
        city: 'Huế',
        tempC: 27,
        feelsLikeC: 29,
        condition: 'Nắng nhẹ',
        humidity: 74,
        windKmh: 14,
        aqiLabel: 'Tốt (AQI 31)',
      ),
      _ => CityWeather(
        city: city,
        tempC: 24,
        feelsLikeC: 25,
        condition: 'Trời quang, dễ chịu',
        humidity: 68,
        windKmh: 12,
        aqiLabel: 'Khá (AQI 48)',
      ),
    };
  }

  @override
  Future<List<CityStoryGroup>> getCityStories() async => const [
    CityStoryGroup(
      id: 'st_hn',
      city: 'Hà Nội',
      highlight: 'Phố cổ đêm',
      color: Color(0xFF10A3FE),
    ),
    CityStoryGroup(
      id: 'st_ha',
      city: 'Hội An',
      highlight: 'Đèn lồng 2026',
      color: Color(0xFFF59E0B),
    ),
    CityStoryGroup(
      id: 'st_dl',
      city: 'Đà Lạt',
      highlight: 'Săn mây sớm',
      color: Color(0xFF0DBA66),
    ),
    CityStoryGroup(
      id: 'st_hue',
      city: 'Huế',
      highlight: 'Sông Hương',
      color: Color(0xFFFF3B6B),
      viewed: true,
    ),
  ];

  @override
  Future<List<FriendMapPin>> getFriendPins() async => const [
    FriendMapPin(
      id: 'fp_1',
      name: 'Nguyễn Thu Hường',
      initials: 'TH',
      placeName: 'Hồ Hoàn Kiếm, Hà Nội',
      tripTitle: 'Cuối cùng cũng đi du lịch chung',
      lat: 21.031,
      lng: 105.852,
      color: Color(0xFFFF3B6B),
    ),
    FriendMapPin(
      id: 'fp_2',
      name: 'Matchaa',
      initials: 'MA',
      placeName: 'Chùa Thiên Mụ, Huế',
      tripTitle: 'Huế 3N2D 2026',
      lat: 16.458,
      lng: 107.552,
      color: Color(0xFF10A3FE),
    ),
    FriendMapPin(
      id: 'fp_3',
      name: 'Linsie',
      initials: 'LS',
      placeName: 'Đà Lạt',
      tripTitle: 'Cafe rừng thông',
      lat: 11.946,
      lng: 108.458,
      color: Color(0xFF0DBA66),
    ),
  ];
}

class RemoteExploreRepository implements ExploreRepository {
  RemoteExploreRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async {
    final hasQuery = query != null && query.trim().isNotEmpty;
    final hasCity = city != null && city.isNotEmpty && city != 'Tất cả';
    // lưu response để hiển thị lại khi mất mạng.
    final cacheKey = 'explore_places:${city ?? ''}:${query ?? ''}';
    List<dynamic> rawPlaces;
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        hasQuery ? ApiConfig.placesSearch : ApiConfig.places,
        queryParameters: {
          if (hasQuery) 'q': query.trim(),
          if (!hasQuery && hasCity) 'city': city,
          'limit': 50,
        },
      );
      rawPlaces = res.data ?? const [];
      await OfflineCache.instance.put(cacheKey, rawPlaces);
    } on DioException catch (e) {
      if (!OfflineCache.isNetworkError(e)) rethrow;
      final cached = await OfflineCache.instance.get(cacheKey);
      if (cached == null) rethrow;
      rawPlaces = (cached as List?) ?? const [];
    }
    var savedIds = <String>{};
    try {
      final sRes = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.savedPlacesRecent,
        queryParameters: const {'limit': 100},
      );
      savedIds = (sRes.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => e['placeId'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {}
    final list = rawPlaces
        .map((e) => PlaceSummary.fromJson(e as Map<String, dynamic>))
        .map((p) => savedIds.contains(p.id) ? p.copyWith(isSaved: true) : p)
        .toList();
    if (hasQuery && hasCity) {
      return list.where((p) => p.city == city).toList();
    }
    return list;
  }

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async {
    if (currentlySaved) {
      await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.savedPlacesRemove,
        data: {'placeId': placeId},
      );
      return false;
    }
    try {
      await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.savedPlaces,
        data: {'placeId': placeId},
      );
      return true;
    } catch (_) {
      // Nếu 409 đã lưu trước đó vẫn coi là đang lưu
      return true;
    }
  }

  @override
  Future<List<FoodItem>> getFoods({String? city}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.foods,
      queryParameters: {if (city != null && city.isNotEmpty) 'city': city},
    );
    return (res.data ?? const [])
        .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<CityWeather> getWeather(String city) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.weather,
      queryParameters: {'city': city},
    );
    return CityWeather.fromJson(res.data ?? const {});
  }

  @override
  Future<List<CityStoryGroup>> getCityStories() =>
      MockExploreRepository().getCityStories();

  @override
  Future<List<FriendMapPin>> getFriendPins() =>
      MockExploreRepository().getFriendPins();
}

final exploreRepositoryProvider = Provider<ExploreRepository>((ref) {
  if (EnvConfig.useMock) return MockExploreRepository();
  return RemoteExploreRepository(ref.watch(dioClientProvider));
});
