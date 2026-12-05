import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';

/// Check-in của tôi — khớp `CheckinOut` backend
/// (`GET /v1/api/checkins/mine`).
class MyCheckin {
  const MyCheckin({
    required this.id,
    required this.userId,
    required this.placeId,
    this.tripId,
    this.activityId,
    this.caption,
    this.photoUrls = const [],
    this.photoSource = 'camera',
    this.locationVerified = false,
    this.starsAwarded = 0,
    this.visibility = 'public',
    this.likeCount = 0,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String placeId;
  final String? tripId;
  final String? activityId;
  final String? caption;
  final List<String> photoUrls;
  final String photoSource;
  final bool locationVerified;
  final int starsAwarded;
  final String visibility;
  final int likeCount;
  final DateTime? createdAt;

  factory MyCheckin.fromJson(Map<String, dynamic> json) => MyCheckin(
    id: json['id'] as String? ?? '',
    userId: json['userId'] as String? ?? '',
    placeId: json['placeId'] as String? ?? '',
    tripId: json['tripId'] as String?,
    activityId: json['activityId'] as String?,
    caption: json['caption'] as String?,
    photoUrls: (json['photoUrls'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    photoSource: json['photoSource'] as String? ?? 'camera',
    locationVerified: json['locationVerified'] as bool? ?? false,
    starsAwarded: (json['starsAwarded'] as num?)?.toInt() ?? 0,
    visibility: json['visibility'] as String? ?? 'public',
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}

abstract interface class MyCheckinsRepository {
  /// Lịch sử check-in của tôi (mới nhất trước).
  Future<List<MyCheckin>> getMyCheckins({int limit = 50});
}

class MockMyCheckinsRepository implements MyCheckinsRepository {
  @override
  Future<List<MyCheckin>> getMyCheckins({int limit = 50}) async => const [];
}

class RemoteMyCheckinsRepository implements MyCheckinsRepository {
  RemoteMyCheckinsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<MyCheckin>> getMyCheckins({int limit = 50}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.checkinsMine,
      queryParameters: {'limit': limit},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MyCheckin.fromJson)
        .toList();
  }
}

final myCheckinsRepositoryProvider = Provider<MyCheckinsRepository>((ref) {
  if (EnvConfig.useMock) return MockMyCheckinsRepository();
  return RemoteMyCheckinsRepository(ref.watch(dioClientProvider));
});
