import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'moments_models.dart';

abstract interface class MomentsRepository {
  /// Moments của người tôi đang theo dõi (bài đăng + check-in mới).
  Future<List<Moment>> getMoments();

  /// Đánh dấu đã xem moments.
  Future<void> markMomentsRead();

  /// Theo dõi / bỏ theo dõi 1 người dùng.
  Future<void> followUser(String userId);
  Future<void> unfollowUser(String userId);
}

class MockMomentsRepository implements MomentsRepository {
  @override
  Future<List<Moment>> getMoments() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const [
      Moment(
        id: 'm_mock_1',
        kind: 'post',
        userId: 'kim',
        text: 'Hoàng hôn ở Hội An đẹp nhất năm nay',
        photoUrls: ['assets/images/feed/friends_sea.jpg'],
        placeId: 'hoi-an',
      ),
      Moment(
        id: 'm_mock_2',
        kind: 'checkin',
        userId: 'linh',
        caption: 'Check-in Hồ Hoàn Kiếm buổi sáng',
        photoUrls: ['assets/images/places/hanoi_lake.jpg'],
        placeId: 'hoan-kiem',
      ),
      Moment(
        id: 'm_mock_3',
        kind: 'post',
        userId: 'minh',
        text: 'Cắm trại ở Đà Lạt, ai đi cùng không?',
        photoUrls: ['assets/images/feed/camping.jpg'],
      ),
    ];
  }

  @override
  Future<void> markMomentsRead() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  @override
  Future<void> followUser(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  @override
  Future<void> unfollowUser(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

class RemoteMomentsRepository implements MomentsRepository {
  RemoteMomentsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<Moment>> getMoments() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.followingMoments,
      queryParameters: const {'limit': 50},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(Moment.fromJson)
        .toList();
  }

  @override
  Future<void> markMomentsRead() async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.followingMomentsRead,
      data: const {},
    );
  }

  @override
  Future<void> followUser(String userId) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.following}/$userId',
    );
  }

  @override
  Future<void> unfollowUser(String userId) async {
    await _dioClient.dio.delete<Map<String, dynamic>>(
      '${ApiConfig.following}/$userId',
    );
  }
}

final momentsRepositoryProvider = Provider<MomentsRepository>((ref) {
  if (EnvConfig.useMock) return MockMomentsRepository();
  return RemoteMomentsRepository(ref.watch(dioClientProvider));
});
