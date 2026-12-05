import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'social_location_models.dart';

abstract interface class SocialLocationRepository {
  /// Tạo job xử lý 1 link mạng xã hội (TikTok/Instagram/...).
  /// LƯU Ý: backend là MOCK — trả job "done" ngay, candidates lấy từ
  /// bảng places có sẵn, chưa trích địa điểm thật từ link.
  Future<SocialLocationJob> createJob(String url);

  /// Các job đã tạo của tôi.
  Future<List<SocialLocationJob>> myJobs();

  /// Vùng riêng tư của tôi.
  Future<List<PrivacyZone>> listPrivacyZones();

  /// Thêm 1 vùng riêng tư tại vị trí hiện tại.
  Future<PrivacyZone> createPrivacyZone({
    required String name,
    required double lat,
    required double lng,
    required int radiusM,
  });

  /// Ai được xem vị trí của tôi (lưu local — chưa có endpoint server).
  Future<LocationAudience> loadAudience();
  Future<void> saveAudience(LocationAudience audience);
}

class MockSocialLocationRepository implements SocialLocationRepository {
  final List<SocialLocationJob> _jobs = [];
  final List<PrivacyZone> _zones = [];
  LocationAudience _audience = LocationAudience.friends;

  @override
  Future<SocialLocationJob> createJob(String url) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final job = SocialLocationJob(
      id: 'job_mock_${DateTime.now().millisecondsSinceEpoch}',
      url: url,
      status: 'done',
      candidates: const [
        PlaceCandidate(placeId: 'hoan-kiem', name: 'Hồ Hoàn Kiếm'),
        PlaceCandidate(placeId: 'hoi-an', name: 'Phố cổ Hội An'),
      ],
      note: 'MOCK — chưa trích địa điểm thật từ link; gợi ý lấy từ dữ liệu có sẵn.',
    );
    _jobs.insert(0, job);
    return job;
  }

  @override
  Future<List<SocialLocationJob>> myJobs() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_jobs);
  }

  @override
  Future<List<PrivacyZone>> listPrivacyZones() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_zones);
  }

  @override
  Future<PrivacyZone> createPrivacyZone({
    required String name,
    required double lat,
    required double lng,
    required int radiusM,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final zone = PrivacyZone(
      id: 'pz_mock_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      lat: lat,
      lng: lng,
      radiusM: radiusM,
    );
    _zones.insert(0, zone);
    return zone;
  }

  @override
  Future<LocationAudience> loadAudience() async => _audience;

  @override
  Future<void> saveAudience(LocationAudience audience) async {
    _audience = audience;
  }
}

class RemoteSocialLocationRepository implements SocialLocationRepository {
  RemoteSocialLocationRepository(this._dioClient);

  final DioClient _dioClient;

  static const String _audienceKey = 'location_audience';

  @override
  Future<SocialLocationJob> createJob(String url) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.socialLocationJobs,
      data: {'url': url},
    );
    return SocialLocationJob.fromJson(res.data ?? const {});
  }

  @override
  Future<List<SocialLocationJob>> myJobs() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.socialLocationJobsMe,
      queryParameters: const {'limit': 20},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SocialLocationJob.fromJson)
        .toList();
  }

  @override
  Future<List<PrivacyZone>> listPrivacyZones() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.mePrivacyZones,
      queryParameters: const {'limit': 50},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(PrivacyZone.fromJson)
        .toList();
  }

  @override
  Future<PrivacyZone> createPrivacyZone({
    required String name,
    required double lat,
    required double lng,
    required int radiusM,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.mePrivacyZones,
      data: {
        'name': name,
        'lat': lat,
        'lng': lng,
        'radiusM': radiusM,
      },
    );
    return PrivacyZone.fromJson(res.data ?? const {});
  }

  @override
  Future<LocationAudience> loadAudience() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_audienceKey);
    return LocationAudience.values.firstWhere(
      (a) => a.name == raw,
      orElse: () => LocationAudience.friends,
    );
  }

  @override
  Future<void> saveAudience(LocationAudience audience) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_audienceKey, audience.name);
  }
}

final socialLocationRepositoryProvider =
    Provider<SocialLocationRepository>((ref) {
      if (EnvConfig.useMock) return MockSocialLocationRepository();
      return RemoteSocialLocationRepository(ref.watch(dioClientProvider));
    });
