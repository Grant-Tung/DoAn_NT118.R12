import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/core/network/dio_client.dart';
import 'package:goroute_fe/core/storage/secure_storage_service.dart';
import 'package:goroute_fe/features/feed/application/feed_provider.dart';
import 'package:goroute_fe/features/feed/data/feed_models.dart';
import 'package:goroute_fe/features/feed/data/feed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fallback feed sang mock + làm giàu mock feed (Chunk 4, 2026-12-06):
/// demo chạy ĐẦY ĐỦ bằng mock, không cần backend; remote lỗi/rỗng thì
/// rơi về mock, remote-first vẫn giữ khi backend chạy được.

class _InMemorySecureStorage implements SecureStorageService {
  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> clearTokens() async {}
}

/// Adapter giả: ném lỗi, hoặc trả envelope backend-full theo handler.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final (int, Object?) Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Adapter luôn ném lỗi mạng (giả lập backend chết / mất mạng).
class _ThrowingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      error: 'Connection refused',
    );
  }

  @override
  void close({bool force = false}) {}
}

DioClient _remoteClientWith(HttpClientAdapter adapter) {
  final client = DioClient(_InMemorySecureStorage());
  client.dio.options.baseUrl = 'http://127.0.0.1:9';
  client.dio.httpClientAdapter = adapter;
  return client;
}

Map<String, dynamic> _ok(Object? data) => {'ok': true, 'data': data};

/// Repo giả KHÔNG phải remote: lỗi thì phải giữ màn lỗi, không fallback.
class _ThrowingFakeRepository implements FeedRepository {
  @override
  Future<List<FeedPost>> getForYouPosts() async =>
      throw Exception('no network');

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async => const [];

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async => throw UnimplementedError();

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) async => (isLiked: !currentLiked, likeCount: currentCount);

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) async =>
      !currentSaved;

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) async => throw UnimplementedError();

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
    String? placeId,
    bool locationVerified = false,
  }) async => 0;

  @override
  Future<List<FeedEvent>> getFeedEvents() async => const [];

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) async {}

  @override
  Future<void> recordImpressions(List<String> contentIds) async {}
}

/// Đợi notifier tải xong (kể cả mức sàn skeleton 600ms khi chưa có bài).
Future<FeedState> _loadState(ProviderContainer container) async {
  container.read(feedProvider);
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final state = container.read(feedProvider);
    if (!state.isLoading) return state;
  }
  return container.read(feedProvider);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MockFeedRepository làm giàu (7 -> 11 bài)', () {
    test('tổng >= 10 bài, giữ nguyên 7 bài cũ theo đúng thứ tự', () async {
      final posts = await MockFeedRepository().getForYouPosts();
      expect(posts.length, greaterThanOrEqualTo(10));
      expect(
        posts.take(7).map((p) => p.id).toList(),
        ['post_1', 'post_2', 'post_3', 'post_4', 'post_5', 'post_6', 'post_7'],
      );
      expect(
        posts.skip(7).map((p) => p.id).toList(),
        ['post_8', 'post_9', 'post_10', 'post_11'],
      );
    });

    test('mỗi chip lọc Chuyến đi / Nhà hàng / Đồ uống / Tham quan đều có bài',
        () async {
      final posts = await MockFeedRepository().getForYouPosts();
      final byCategory = <String, int>{};
      for (final p in posts) {
        byCategory[p.category] = (byCategory[p.category] ?? 0) + 1;
      }
      for (final cat in [
        'Chuyến đi',
        'Nhà hàng',
        'Đồ uống',
        'Tham quan',
      ]) {
        expect(
          byCategory[cat] ?? 0,
          greaterThanOrEqualTo(1),
          reason: 'chip "$cat" không có bài nào',
        );
      }
      // Phân bổ sau khi thêm: Chuyến đi 3, Nhà hàng 3, Đồ uống 2,
      // Tham quan 3.
      expect(byCategory, {
        'Chuyến đi': 3,
        'Nhà hàng': 3,
        'Đồ uống': 2,
        'Tham quan': 3,
      });
    });

    test('bài mock mới có like khác 0, có bài có bình luận', () async {
      final posts = await MockFeedRepository().getForYouPosts();
      final added = posts
          .where((p) => {'post_8', 'post_9', 'post_10', 'post_11'}.contains(p.id))
          .toList();
      expect(added.length, 4);
      for (final p in added) {
        expect(p.likeCount, greaterThan(0), reason: '${p.id} like = 0');
        expect(p.images, isNotEmpty, reason: '${p.id} không có ảnh');
      }
      expect(
        posts.where((p) => p.comments.isNotEmpty).length,
        greaterThanOrEqualTo(2),
        reason: 'feed mock phải có bài có bình luận cho tự nhiên',
      );
    });
  });

  group('FeedNotifier fallback sang mock khi remote lỗi/rỗng', () {
    test('(a) remote throw -> hiện bài mock, tổng >= 10, không lỗi',
        () async {
      final repo = RemoteFeedRepository(
        _remoteClientWith(_ThrowingAdapter()),
      );
      final container = ProviderContainer(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final state = await _loadState(container);
      expect(state.error, isNull);
      expect(state.posts.length, greaterThanOrEqualTo(10));
      expect(state.posts.map((p) => p.id), contains('post_8'));
    });

    test('remote trả rỗng -> rơi về mock, tổng >= 10', () async {
      final repo = RemoteFeedRepository(
        _remoteClientWith(
          _FakeAdapter((options) {
            if (options.path == '/v1/api/feed/for-your') {
              return (200, _ok([]));
            }
            return (404, {
              'ok': false,
              'error': {'code': 404, 'message': 'x'},
            });
          }),
        ),
      );
      final container = ProviderContainer(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final state = await _loadState(container);
      expect(state.error, isNull);
      expect(state.posts.length, greaterThanOrEqualTo(10));
    });

    test('remote trả bài thật -> giữ bài remote, KHÔNG fallback sang mock',
        () async {
      final repo = RemoteFeedRepository(
        _remoteClientWith(
          _FakeAdapter((options) {
            if (options.path == '/v1/api/feed/for-your') {
              return (200, _ok([
                    {
                      'kind': 'post',
                      'id': 'remote_1',
                      'userId': 'u1',
                      'authorName': 'Người Thật',
                      'text': 'Bài từ backend thật',
                      'photoUrls': <String>[],
                      'placeId': null,
                      'createdAt': '2026-12-06T10:00:00',
                    },
                  ]));
            }
            if (options.path == '/v1/api/users') {
              return (200, _ok([]));
            }
            if (options.path == '/v1/api/places') {
              return (200, _ok([]));
            }
            return (404, {
              'ok': false,
              'error': {'code': 404, 'message': 'x'},
            });
          }),
        ),
      );
      final container = ProviderContainer(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final state = await _loadState(container);
      expect(state.error, isNull);
      expect(state.posts.map((p) => p.id).toList(), ['remote_1']);
    });

    test('repo không phải remote mà lỗi -> giữ màn lỗi, không fallback',
        () async {
      final container = ProviderContainer(
        overrides: [
          feedRepositoryProvider.overrideWithValue(_ThrowingFakeRepository()),
        ],
      );
      addTearDown(container.dispose);

      final state = await _loadState(container);
      expect(state.posts, isEmpty);
      expect(state.error, isNotNull);
    });
  });
}
