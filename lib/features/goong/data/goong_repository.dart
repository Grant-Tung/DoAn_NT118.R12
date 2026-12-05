import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'goong_models.dart';

abstract interface class GoongRepository {
  /// Gợi ý địa điểm theo từ khóa (qua proxy `/goong/autocomplete`).
  Future<List<GoongSuggestion>> autocomplete(String input);

  /// Tọa độ của 1 địa chỉ (qua proxy `/goong/geocode`).
  Future<GoongGeocodeResult> geocode(String address);

  /// Chi tiết 1 địa điểm theo placeId (qua proxy `/goong/place-detail`).
  Future<GoongSuggestion?> placeDetail(String placeId);
}

List<GoongSuggestion> _parseSuggestions(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(GoongSuggestion.fromJson)
      .where((s) => s.placeId.isNotEmpty && s.name.isNotEmpty)
      .toList();
}

class MockGoongRepository implements GoongRepository {
  /// Cùng 3 gợi ý mẫu Hà Nội mà backend MOCK trả khi bảng places trống
  /// (xem `_GOONG_SAMPLES` trong `backend/app/routers/system.py`).
  static const _samples = [
    GoongSuggestion(
      placeId: 'goong-sample-hoan-kiem',
      name: 'Hồ Hoàn Kiếm',
      address: 'Hoàn Kiếm, Hà Nội',
      lat: 21.0278,
      lng: 105.8342,
    ),
    GoongSuggestion(
      placeId: 'goong-sample-nha-tho-lon',
      name: 'Nhà Thờ Lớn Hà Nội',
      address: 'Hoàn Kiếm, Hà Nội',
    ),
    GoongSuggestion(
      placeId: 'goong-sample-lang-chu-tich',
      name: 'Lăng Chủ tịch Hồ Chí Minh',
      address: 'Ba Đình, Hà Nội',
    ),
  ];

  @override
  Future<List<GoongSuggestion>> autocomplete(String input) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final q = input.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _samples
        .where(
          (s) =>
              s.name.toLowerCase().contains(q) ||
              s.address.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<GoongGeocodeResult> geocode(String address) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const GoongGeocodeResult(
      lat: 21.0278,
      lng: 105.8342,
      note: 'MOCK — tọa độ mặc định Hà Nội (chưa có key Goong)',
    );
  }

  @override
  Future<GoongSuggestion?> placeDetail(String placeId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    try {
      return _samples.firstWhere((s) => s.placeId == placeId);
    } on StateError {
      return null;
    }
  }
}

class RemoteGoongRepository implements GoongRepository {
  RemoteGoongRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<GoongSuggestion>> autocomplete(String input) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.goongAutocomplete,
      queryParameters: {'input': input},
    );
    return _parseSuggestions(res.data);
  }

  @override
  Future<GoongGeocodeResult> geocode(String address) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.goongGeocode,
      queryParameters: {'address': address},
    );
    return GoongGeocodeResult.fromJson(res.data ?? const {});
  }

  @override
  Future<GoongSuggestion?> placeDetail(String placeId) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.goongPlaceDetail,
      queryParameters: {'placeId': placeId},
    );
    final data = res.data ?? const {};
    if (data.isEmpty) return null;
    return GoongSuggestion.fromJson(data);
  }
}

final goongRepositoryProvider = Provider<GoongRepository>((ref) {
  if (EnvConfig.useMock) return MockGoongRepository();
  return RemoteGoongRepository(ref.watch(dioClientProvider));
});
