import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/api_config.dart';
import '../config/env_config.dart';
import '../storage/secure_storage_service.dart';

/// Lớp DioClient tách riêng để sau này chỉ cần truyền `--dart-define=API_BASE_URL=...`
/// là chạy với backend thật mà không sửa UI.
///
/// Tương thích cả 2 backend:
/// - MVP: trả JSON phẳng (`{"accessToken":..., "user":...}`).
/// - backend: trả envelope (`{"ok": true, "data": {...}}`),
/// được bóc ở [onResponse] trước khi tới repository.
class DioClient {
  DioClient(this._secureStorage)
    : dio = Dio(
        BaseOptions(
          baseUrl: EnvConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
          headers: const {'Content-Type': 'application/json'},
        ),
      ),
      _refreshDio = Dio(
        BaseOptions(
          baseUrl: EnvConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
          headers: const {'Content-Type': 'application/json'},
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _secureStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          assert(() {
            print('[API OK] ${response.requestOptions.method} '
                '${response.requestOptions.path} '
                'status=${response.statusCode}');
            return true;
          }());
          // Bóc envelope backend: {"ok": true, "data": X} hoặc
          // {"data": X} -> X. JSON phẳng (không có key "data") giữ nguyên.
          // Envelope lỗi (ok == false) không bóc để repository vẫn thấy.
          final data = response.data;
          if (data is Map &&
              data.containsKey('data') &&
              data['ok'] != false) {
            response.data = data['data'];
          }
          handler.next(response);
        },
        onError: (error, handler) async {
          assert(() {
            print('[API ERROR] ${error.requestOptions.method} '
                '${error.requestOptions.path} '
                'status=${error.response?.statusCode} '
                'hasToken=${error.requestOptions.headers.containsKey("Authorization")}');
            return true;
          }());
          // Refresh JWT tối đa 1 lần khi 401; cờ extra['__retried']
          // chặn vòng lặp nếu lần thử lại cũng 401.
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.startsWith('/v1/api/auth/') &&
              error.requestOptions.headers.containsKey('Authorization') &&
              EnvConfig.apiBaseUrl.isNotEmpty &&
              error.requestOptions.extra['__retried'] != true) {
            final tokens = await _refreshTokens();
            if (tokens != null) {
              final options = error.requestOptions
                ..extra['__retried'] = true
                ..headers['Authorization'] =
                    'Bearer ${tokens['accessToken']}';
              try {
                final retry = await dio.fetch<dynamic>(options);
                return handler.resolve(retry);
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final SecureStorageService _secureStorage;
  final Dio dio;

  /// Dio trần, không interceptor, chỉ dùng cho cuộc gọi refresh token
  /// để tránh refresh tự gọi lại chính nó qua onRequest/onError.
  final Dio _refreshDio;

  /// Future refresh đang chạy (nếu có). Các request 401 đồng thời
  /// cùng chờ 1 lần refresh thay vì mỗi request refresh riêng.
  Future<Map<String, String>?>? _refreshFuture;

  Future<Map<String, String>?> _refreshTokens() {
    if (_refreshFuture != null) return _refreshFuture!;
    final completer = Completer<Map<String, String>?>();
    _refreshFuture = completer.future;
    unawaited(_doRefresh(completer));
    return completer.future;
  }

  Future<void> _doRefresh(Completer<Map<String, String>?> completer) async {
    try {
      final refresh = await _secureStorage.getRefreshToken();
      if (refresh == null || refresh.isEmpty) {
        completer.complete(null);
        return;
      }
      final res = await _refreshDio.post<Map<String, dynamic>>(
        ApiConfig.authRefresh,
        data: {'refreshToken': refresh},
      );
      // Refresh dio không có interceptor nên tự bóc envelope ở đây.
      final data = _unwrapMap(res.data);
      final newAccess = data['accessToken'] as String?;
      if (newAccess == null || newAccess.isEmpty) {
        completer.complete(null);
        return;
      }
      final newRefresh = data['refreshToken'] as String? ?? refresh;
      await _secureStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      completer.complete({
        'accessToken': newAccess,
        'refreshToken': newRefresh,
      });
    } catch (_) {
      await _secureStorage.clearTokens();
      if (!completer.isCompleted) completer.complete(null);
    } finally {
      _refreshFuture = null;
    }
  }

  /// Trả về map con trong key "data" nếu có, ngược lại trả nguyên map.
  /// Dùng cho response chưa qua interceptor (vd: cuộc gọi refresh).
  static Map<String, dynamic> _unwrapMap(Map<String, dynamic>? map) {
    if (map == null) return <String, dynamic>{};
    final data = map['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return map;
  }
}

final dioClientProvider = Provider<DioClient>(
  (ref) => DioClient(ref.watch(secureStorageProvider)),
);
