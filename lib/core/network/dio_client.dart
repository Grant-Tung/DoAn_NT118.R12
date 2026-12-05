import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/api_config.dart';
import '../config/env_config.dart';
import '../storage/secure_storage_service.dart';

/// Lớp DioClient tách riêng để sau này chỉ cần truyền `--dart-define=API_BASE_URL=...`
/// là chạy với backend thật mà không sửa UI.
class DioClient {
  DioClient(this._secureStorage)
    : dio = Dio(
        BaseOptions(
          baseUrl: EnvConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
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
          final body = response.data;
          if (body is Map<String, dynamic> &&
              body.containsKey('ok') &&
              body.containsKey('data')) {
            response.data = body['data'];
          }
          handler.next(response);
        },
        onError: (error, handler) async {
          // shortcut: refresh JWT 1 lần khi 401; chưa có offline request replay queue (làm ở phase sau)
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains(ApiConfig.authRefresh) &&
              EnvConfig.apiBaseUrl.isNotEmpty) {
            final refresh = await _secureStorage.getRefreshToken();
            if (refresh != null && refresh.isNotEmpty) {
              try {
                final res = await dio.post<Map<String, dynamic>>(
                  ApiConfig.authRefresh,
                  data: {'refreshToken': refresh},
                );
                final newAccess = res.data?['accessToken'] as String?;
                final newRefresh =
                    res.data?['refreshToken'] as String? ?? refresh;
                if (newAccess != null) {
                  await _secureStorage.saveTokens(
                    accessToken: newAccess,
                    refreshToken: newRefresh,
                  );
                  error.requestOptions.headers['Authorization'] =
                      'Bearer $newAccess';
                  final retry = await dio.fetch<dynamic>(error.requestOptions);
                  return handler.resolve(retry);
                }
              } catch (_) {
                await _secureStorage.clearTokens();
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
}

final dioClientProvider = Provider<DioClient>(
  (ref) => DioClient(ref.watch(secureStorageProvider)),
);
