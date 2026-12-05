import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'passport_models.dart';

/// Repository Hộ chiếu (`/v1/api/passport`).
///
/// Backend tính hộ chiếu PHÒNG THỦ từ bảng check-ins (cụm C): nếu chưa
/// có check-in nào thì trả rỗng (`provinces: []`, `stamps: 0`) kèm meta
/// note — UI phải hiển thị empty state, KHÔNG tự bịa số tỉnh/tem.
abstract interface class PassportRepository {
  Future<Passport> getMyPassport();
  Future<List<PassportTimelineItem>> getTimeline({int limit = 50});
  Future<List<PassportMapPoint>> getMapPoints();
  Future<List<PassportLocation>> getLocationsMap();
  Future<Passport> getUserPassport(String userId);
}

List<T> _parseList<T>(
  dynamic data,
  T Function(Map<String, dynamic>) fromJson,
) {
  final list = data is List
      ? data
      : (data is Map<String, dynamic> && data['items'] is List
            ? data['items'] as List
            : const []);
  return list.whereType<Map<String, dynamic>>().map(fromJson).toList();
}

class MockPassportRepository implements PassportRepository {
  // Mock rỗng có chủ đích: hộ chiếu chỉ có nghĩa khi có check-in thật.
  // Không bịa tỉnh/tem (đặc biệt KHÔNG dùng số 18/34 từ ảnh cũ).
  static const _empty = Passport();

  @override
  Future<Passport> getMyPassport() async => _empty;

  @override
  Future<List<PassportTimelineItem>> getTimeline({int limit = 50}) async =>
      const [];

  @override
  Future<List<PassportMapPoint>> getMapPoints() async => const [];

  @override
  Future<List<PassportLocation>> getLocationsMap() async => const [];

  @override
  Future<Passport> getUserPassport(String userId) async => _empty;
}

class RemotePassportRepository implements PassportRepository {
  RemotePassportRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<Passport> getMyPassport() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.passport,
    );
    return Passport.fromJson(res.data ?? const {});
  }

  @override
  Future<List<PassportTimelineItem>> getTimeline({int limit = 50}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.passportTimeline,
      queryParameters: {'limit': limit},
    );
    return _parseList(res.data, PassportTimelineItem.fromJson);
  }

  @override
  Future<List<PassportMapPoint>> getMapPoints() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.passportMap,
    );
    final data = res.data ?? const {};
    return _parseList(data['points'], PassportMapPoint.fromJson);
  }

  @override
  Future<List<PassportLocation>> getLocationsMap() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.passportLocationsMap,
    );
    final data = res.data ?? const {};
    return _parseList(data['locations'], PassportLocation.fromJson);
  }

  @override
  Future<Passport> getUserPassport(String userId) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.passport}/users/$userId',
    );
    return Passport.fromJson(res.data ?? const {});
  }
}

final passportRepositoryProvider = Provider<PassportRepository>((ref) {
  if (EnvConfig.useMock) return MockPassportRepository();
  return RemotePassportRepository(ref.watch(dioClientProvider));
});
