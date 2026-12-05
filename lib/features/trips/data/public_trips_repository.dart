import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';

/// Trip công khai (tóm tắt) — `GET /v1/api/public/trips/search` và
/// `GET /v1/api/trips/following`.
///
/// Backend trả hàng trip thô từ bảng `trips` (chưa có schema Out riêng)
/// nên parse chịu thiếu field: chỉ `id` là bắt buộc, còn lại optional.
class PublicTripSummary {
  const PublicTripSummary({
    required this.id,
    this.title = '',
    this.description = '',
    this.coverImageUrl,
    this.startDate,
    this.endDate,
  });

  final String id;
  final String title;
  final String description;
  final String? coverImageUrl;
  final DateTime? startDate;
  final DateTime? endDate;

  factory PublicTripSummary.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) =>
        v is String ? DateTime.tryParse(v) : null;
    return PublicTripSummary(
      id: (json['id'] as Object?)?.toString() ?? '',
      title:
          (json['title'] as String?) ??
          (json['name'] as String?) ??
          '',
      description: (json['description'] as String?) ?? '',
      coverImageUrl:
          (json['coverImage'] as String?) ??
          (json['coverImageUrl'] as String?) ??
          (json['image'] as String?),
      startDate:
          parseDate(json['startDate']) ?? parseDate(json['start_date']),
      endDate: parseDate(json['endDate']) ?? parseDate(json['end_date']),
    );
  }
}

abstract interface class PublicTripsRepository {
  /// Tìm trip công khai theo từ khóa (`GET /public/trips/search?q=...`).
  Future<List<PublicTripSummary>> searchPublicTrips(String query);

  /// Trip của người tôi đang theo dõi (`GET /trips/following`).
  /// LƯU Ý backend: nếu bảng `follows` chưa có thì trả [] kèm meta note.
  Future<List<PublicTripSummary>> getFollowingTrips({int limit = 50});
}

List<PublicTripSummary> _parseTrips(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(PublicTripSummary.fromJson)
      .toList();
}

class MockPublicTripsRepository implements PublicTripsRepository {
  @override
  Future<List<PublicTripSummary>> searchPublicTrips(String query) async =>
      const [];

  @override
  Future<List<PublicTripSummary>> getFollowingTrips({int limit = 50}) async =>
      const [];
}

class RemotePublicTripsRepository implements PublicTripsRepository {
  RemotePublicTripsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PublicTripSummary>> searchPublicTrips(String query) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.publicTripsSearch,
      queryParameters: {'q': query},
    );
    return _parseTrips(res.data);
  }

  @override
  Future<List<PublicTripSummary>> getFollowingTrips({int limit = 50}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.tripsFollowing,
      queryParameters: {'limit': limit},
    );
    return _parseTrips(res.data);
  }
}

final publicTripsRepositoryProvider = Provider<PublicTripsRepository>((ref) {
  if (EnvConfig.useMock) return MockPublicTripsRepository();
  return RemotePublicTripsRepository(ref.watch(dioClientProvider));
});
