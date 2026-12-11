/// Cấu hình môi trường qua `--dart-define` (không hardcode key/token trong code).
class EnvConfig {
  const EnvConfig._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String mapboxAccessToken = String.fromEnvironment(
    'MAPBOX_ACCESS_TOKEN',
  );
  static const bool forceMock = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: true,
  );

  /// Cấu hình API AI cho chat trợ lý Grunt (tùy chọn).
  ///
  /// Cả 3 giá trị đều mặc định rỗng và chỉ được cấp qua `--dart-define`
  /// khi chạy/build, ví dụ:
  /// `--dart-define=AI_API_KEY=... --dart-define=AI_BASE_URL=...`
  /// `--dart-define=AI_MODEL=...`
  ///
  /// Thiếu bất kỳ giá trị nào thì Grunt dùng bộ phản hồi local,
  /// không gọi mạng. Key không nằm trong code và không nằm trong
  /// bản đóng gói nộp.
  static const String aiApiKey = String.fromEnvironment('AI_API_KEY');
  static const String aiBaseUrl = String.fromEnvironment('AI_BASE_URL');
  static const String aiModel = String.fromEnvironment('AI_MODEL');

  /// Chỉ gọi API AI thật khi có đủ cả key, base URL và model.
  static bool get hasAiConfig =>
      aiApiKey.trim().isNotEmpty &&
      aiBaseUrl.trim().isNotEmpty &&
      aiModel.trim().isNotEmpty;

  static bool get useMock => forceMock || apiBaseUrl.isEmpty;
}
