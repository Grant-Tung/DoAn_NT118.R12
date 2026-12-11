import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/files/upload_mime.dart';
import 'package:travelplanner/core/network/dio_client.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_repository.dart';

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

/// Adapter giả: ghi lại mọi request, trả envelope backend.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final (int, Object?) Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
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

DioClient _dioClientWith(
  (int, Object?) Function(RequestOptions options) handler,
) {
  final client = DioClient(_InMemorySecureStorage());
  client.dio.options.baseUrl = 'http://127.0.0.1:9';
  client.dio.httpClientAdapter = _FakeAdapter(handler);
  return client;
}

Map<String, dynamic> _ok(Object? data) => {'ok': true, 'data': data};

void main() {
  group('toggleSave dùng /saved-posts (không còn POST /posts/{id}/save)', () {
    test('lưu mới: POST /v1/api/saved-posts {postId} -> true', () async {
      late _FakeAdapter adapter;
      final dioClient = _dioClientWith((options) {
        if (options.path == '/v1/api/saved-posts' &&
            options.method == 'POST') {
          return (200, _ok({'id': 's1', 'postId': 'p1'}));
        }
        return (404, {'ok': false, 'error': {'code': 404, 'message': 'x'}});
      });
      adapter = dioClient.dio.httpClientAdapter as _FakeAdapter;
      final repo = RemoteFeedRepository(dioClient);
      expect(await repo.toggleSave('p1', false), isTrue);
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.path, '/v1/api/saved-posts');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.data, {'postId': 'p1'});
    });

    test('lưu trùng (409) -> true, không throw', () async {
      final dioClient = _dioClientWith(
        (_) => (409, {
          'ok': false,
          'error': {'code': 409, 'message': 'Bài đăng đã được lưu trước đó'},
        }),
      );
      final repo = RemoteFeedRepository(dioClient);
      expect(await repo.toggleSave('p1', false), isTrue);
    });

    test('bỏ lưu: GET /saved-posts tìm savedId rồi DELETE -> false',
        () async {
      late _FakeAdapter adapter;
      final dioClient = _dioClientWith((options) {
        if (options.path == '/v1/api/saved-posts' &&
            options.method == 'GET') {
          return (200, _ok([
            {'id': 's9', 'userId': 'u1', 'postId': 'p1'},
            {'id': 's8', 'userId': 'u1', 'postId': 'p2'},
          ]));
        }
        if (options.path == '/v1/api/saved-posts/s9' &&
            options.method == 'DELETE') {
          return (200, _ok({'ok': true}));
        }
        return (404, {'ok': false, 'error': {'code': 404, 'message': 'x'}});
      });
      adapter = dioClient.dio.httpClientAdapter as _FakeAdapter;
      final repo = RemoteFeedRepository(dioClient);
      expect(await repo.toggleSave('p1', true), isFalse);
      expect(
        adapter.requests.map((r) => '${r.method} ${r.path}').toList(),
        ['GET /v1/api/saved-posts', 'DELETE /v1/api/saved-posts/s9'],
      );
    });

    test('bỏ lưu khi không có trong danh sách -> false, không DELETE',
        () async {
      late _FakeAdapter adapter;
      final dioClient = _dioClientWith((options) {
        if (options.method == 'GET') {
          return (200, _ok([
            {'id': 's8', 'userId': 'u1', 'postId': 'p2'},
          ]));
        }
        return (404, {'ok': false, 'error': {'code': 404, 'message': 'x'}});
      });
      adapter = dioClient.dio.httpClientAdapter as _FakeAdapter;
      final repo = RemoteFeedRepository(dioClient);
      expect(await repo.toggleSave('p1', true), isFalse);
      expect(adapter.requests, hasLength(1));
    });
  });

  group('marketplace-chat không gấp đôi /conversations', () {
    test('GET đúng /v1/api/marketplace-chat/conversations', () async {
      late _FakeAdapter adapter;
      final dioClient = _dioClientWith((options) {
        if (options.path == '/v1/api/marketplace-chat/conversations') {
          return (200, _ok([
            {
              'id': 'c1',
              'title': 'Hỏi tour',
              'partnerName': 'P',
              'lastMessage': 'hi',
            },
          ]));
        }
        return (404, {'ok': false, 'error': {'code': 404, 'message': 'x'}});
      });
      adapter = dioClient.dio.httpClientAdapter as _FakeAdapter;
      final repo = RemoteMarketplaceRepository(dioClient);
      final convs = await repo.getPartnerConversations();
      expect(convs, hasLength(1));
      expect(convs.single.id, 'c1');
      expect(adapter.requests.single.path,
          '/v1/api/marketplace-chat/conversations');
    });

    test('POST đúng /v1/api/marketplace-chat/conversations/{id}/messages',
        () async {
      late _FakeAdapter adapter;
      final dioClient = _dioClientWith((options) {
        if (options.path ==
                '/v1/api/marketplace-chat/conversations/c1/messages' &&
            options.method == 'POST') {
          return (200, _ok({'id': 'm1', 'text': 'hi', 'senderId': 'u1'}));
        }
        return (404, {'ok': false, 'error': {'code': 404, 'message': 'x'}});
      });
      adapter = dioClient.dio.httpClientAdapter as _FakeAdapter;
      final repo = RemoteMarketplaceRepository(dioClient);
      final msg = await repo.sendPartnerMessage('c1', 'hi');
      expect(msg.text, 'hi');
      expect(adapter.requests.single.path,
          '/v1/api/marketplace-chat/conversations/c1/messages');
    });
  });

  group('uploadContentType', () {
    test('map đuôi ảnh/video/âm thanh, đuôi lạ -> null', () {
      expect(uploadContentType('a.jpg')?.mimeType, 'image/jpeg');
      expect(uploadContentType('A.PNG')?.mimeType, 'image/png');
      expect(uploadContentType('a.webp')?.mimeType, 'image/webp');
      expect(uploadContentType('a.heic')?.mimeType, 'image/heic');
      expect(uploadContentType('a.mp4')?.mimeType, 'video/mp4');
      expect(uploadContentType('a.mp3')?.mimeType, 'audio/mpeg');
      expect(uploadContentType('a.exe'), isNull);
      expect(uploadContentType('a.html'), isNull);
      expect(uploadContentType('noext'), isNull);
    });
  });
}
