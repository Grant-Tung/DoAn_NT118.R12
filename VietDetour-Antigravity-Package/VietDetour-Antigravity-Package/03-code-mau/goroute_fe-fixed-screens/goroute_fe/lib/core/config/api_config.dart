/// API config. The real base URL was NOT recoverable from static analysis
/// (only the host onestudy.id.vn was seen via deep link). Until the real
/// base URL is confirmed by traffic capture, all data comes from the
/// local mock interceptor (see dio_client.dart) and MockData.
/// Swap [baseUrl] here — and only here — when the real backend is known.
class ApiConfig {
  static const String baseUrl = 'https://api.mock.local';
  static const String apiPrefix = '/v1/api';
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);
}
