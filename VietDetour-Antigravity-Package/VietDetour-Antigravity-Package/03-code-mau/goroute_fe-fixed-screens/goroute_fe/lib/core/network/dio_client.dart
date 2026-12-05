import 'package:dio/dio.dart';
import '../config/api_config.dart';

/// Dio client with a mock interceptor.
/// All requests are answered locally with canned JSON so the app runs
/// with zero backend. When the real base URL is known, remove the
/// [MockInterceptor] — screens keep working because they read the same
/// shapes via repositories (see MockData).
class DioClient {
  DioClient._(this.dio);
  final Dio dio;

  factory DioClient.create({bool mock = true}) {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl + ApiConfig.apiPrefix,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: {'Content-Type': 'application/json'},
      ),
    );
    if (mock) dio.interceptors.add(MockInterceptor());
    return DioClient._(dio);
  }
}

/// Returns canned responses for the main read endpoints.
class MockInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final path = options.path;
    if (path.contains('/feed')) {
      return handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'data': [
              {'author': 'Nhu Ngoc Nguyen', 'place': 'Airdream Forest Station'},
              {'author': 'alexanartist', 'place': 'Lễ hội Đèn lồng Quốc tế Hội An 2026'},
            ],
          },
        ),
      );
    }
    if (path.contains('/places')) {
      return handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'data': [
              {'name': 'Hồ Hoàn Kiếm', 'rating': 4.7, 'reviews': 12641},
              {'name': 'Nhà Thờ Lớn Hà Nội', 'rating': 4.6, 'reviews': 7586},
            ],
          },
        ),
      );
    }
    // Unknown mock path: empty success so the UI never crashes on mock.
    return handler.resolve(
      Response(requestOptions: options, statusCode: 200, data: {'data': []}),
    );
  }
}
