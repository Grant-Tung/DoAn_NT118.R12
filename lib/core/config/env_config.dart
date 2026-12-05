/// Cấu hình môi trường qua `--dart-define` (KHÔNG hardcode key/token của app gốc).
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

  static bool get useMock => forceMock || apiBaseUrl.isEmpty;
}
