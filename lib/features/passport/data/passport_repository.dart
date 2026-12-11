import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'passport_models.dart';

/// Repository Hộ chiếu (`/v1/api/passport`).
///
/// Backend tính hộ chiếu từ bảng check-ins; remote rỗng thì UI hiện
/// empty state. Bản demo offline (mock) dùng dữ liệu mẫu của tài
/// khoản Công Tùng @congtung.di: 14 tỉnh (5 Bắc + 6 Trung + 3 Nam),
/// khớp `provinceCount: 14` ở Profile.
abstract interface class PassportRepository {
  Future<Passport> getMyPassport();
  Future<List<PassportTimelineItem>> getTimeline({int limit = 50});
  Future<List<PassportMapPoint>> getMapPoints();
  Future<List<PassportLocation>> getLocationsMap();
  Future<Passport> getUserPassport(String userId);
}

List<T> _parseList<T>(dynamic data, T Function(Map<String, dynamic>) fromJson) {
  final list = data is List
      ? data
      : (data is Map<String, dynamic> && data['items'] is List
            ? data['items'] as List
            : const []);
  return list.whereType<Map<String, dynamic>>().map(fromJson).toList();
}

class MockPassportRepository implements PassportRepository {
  // Dữ liệu mẫu demo offline của Công Tùng @congtung.di: 14 tỉnh
  // (5 Bắc + 6 Trung + 3 Nam), 12 tem khớp checkinCount ở Profile.
  static final _passport = Passport(
    provinces: visitedProvinceCatalog.map((p) => p.name).toList(),
    visitedWards: const [
      'Hoàn Kiếm',
      'Bãi Cháy',
      'Sa Pa',
      'Đồng Văn',
      'Hoa Lư',
      'Phú Hội',
      'Hải Châu',
      'Hội An',
      'Quy Nhơn',
      'Nha Trang',
      'Đà Lạt',
      'Ninh Kiều',
    ],
    stamps: 12,
  );

  // Timeline chuyến đã qua (mới nhất trước), địa điểm khớp các tỉnh
  // trong catalog để bản đồ/timeline/thống kê cùng một nguồn.
  static final _timeline = <PassportTimelineItem>[
    PassportTimelineItem(
      tripTitle: 'Săn mây Sa Pa',
      placeName: 'Sa Pa',
      province: 'Lào Cai',
      lat: 22.3360,
      lng: 103.8440,
      visitedAt: DateTime(2026, 11, 15),
    ),
    PassportTimelineItem(
      tripTitle: 'Biển xanh Quy Nhơn',
      placeName: 'Quy Nhơn',
      province: 'Bình Định',
      lat: 13.7765,
      lng: 109.2237,
      visitedAt: DateTime(2026, 9, 6),
    ),
    PassportTimelineItem(
      tripTitle: 'Hè ở Nha Trang',
      placeName: 'Nha Trang',
      province: 'Khánh Hòa',
      lat: 12.2388,
      lng: 109.1967,
      visitedAt: DateTime(2026, 7, 18),
    ),
    PassportTimelineItem(
      tripTitle: 'Đèn lồng Hội An',
      placeName: 'Hội An',
      province: 'Quảng Nam',
      lat: 15.8801,
      lng: 108.3380,
      visitedAt: DateTime(2026, 5, 2),
    ),
    PassportTimelineItem(
      tripTitle: 'Foodtour Đà Nẵng',
      placeName: 'Đà Nẵng',
      province: 'Đà Nẵng',
      lat: 16.0544,
      lng: 108.2022,
      visitedAt: DateTime(2026, 4, 11),
    ),
    PassportTimelineItem(
      tripTitle: 'Cố đô Huế mùa xuân',
      placeName: 'Huế',
      province: 'Huế',
      lat: 16.4637,
      lng: 107.5909,
      visitedAt: DateTime(2026, 3, 21),
    ),
    PassportTimelineItem(
      tripTitle: 'Đà Lạt mùa hoa',
      placeName: 'Đà Lạt',
      province: 'Lâm Đồng',
      lat: 11.9404,
      lng: 108.4583,
      visitedAt: DateTime(2025, 12, 20),
    ),
    PassportTimelineItem(
      tripTitle: 'Du thuyền Hạ Long',
      placeName: 'Hạ Long',
      province: 'Quảng Ninh',
      lat: 20.9599,
      lng: 107.0425,
      visitedAt: DateTime(2025, 10, 4),
    ),
    PassportTimelineItem(
      tripTitle: 'Chợ nổi Cái Răng',
      placeName: 'Cần Thơ',
      province: 'Cần Thơ',
      lat: 10.0452,
      lng: 105.7469,
      visitedAt: DateTime(2025, 8, 16),
    ),
    PassportTimelineItem(
      tripTitle: 'Cuối tuần ở Vũng Tàu',
      placeName: 'Vũng Tàu',
      province: 'Bà Rịa - Vũng Tàu',
      lat: 10.3460,
      lng: 107.0843,
      visitedAt: DateTime(2025, 6, 7),
    ),
    PassportTimelineItem(
      tripTitle: 'Hà Giang loop',
      placeName: 'Đồng Văn',
      province: 'Hà Giang',
      lat: 23.2780,
      lng: 105.3620,
      visitedAt: DateTime(2025, 4, 12),
    ),
    PassportTimelineItem(
      tripTitle: 'Tràng An - Ninh Bình',
      placeName: 'Tràng An',
      province: 'Ninh Bình',
      lat: 20.2506,
      lng: 105.9745,
      visitedAt: DateTime(2025, 2, 22),
    ),
  ];

  @override
  Future<Passport> getMyPassport() async => _passport;

  @override
  Future<List<PassportTimelineItem>> getTimeline({int limit = 50}) async =>
      _timeline.take(limit).toList();

  @override
  Future<List<PassportMapPoint>> getMapPoints() async => [
    for (final province in visitedProvinceCatalog)
      PassportMapPoint(
        lat: province.lat,
        lng: province.lng,
        name: province.name,
        province: province.name,
      ),
  ];

  @override
  Future<List<PassportLocation>> getLocationsMap() async => [
    for (final item in _timeline)
      PassportLocation(
        lat: item.lat,
        lng: item.lng,
        name: item.placeName,
        visitedAt: item.visitedAt,
      ),
  ];

  @override
  Future<Passport> getUserPassport(String userId) async => _passport;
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
