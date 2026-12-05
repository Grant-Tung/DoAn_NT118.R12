/// App environment config (mock build).
/// No real keys or tokens are stored here — the original app's
/// MAPBOX_ACCESS_TOKEN and google_api_key values are NOT copied anywhere
/// in this project (only their type + location were noted in the spec).
class EnvConfig {
  static const String appName = 'OnDetour';
  static const String packageName = 'app.ondetour';
  static const String version = '1.0.27';
  static const bool useMockData = true;

  /// Mapbox access token: EMPTY in this mock build. The user must supply
  /// their own token (e.g. via --dart-define=MAPBOX_ACCESS_TOKEN=...)
  /// before the real Mapbox map can load. Until then the app uses
  /// flutter_map + OpenStreetMap tiles (see "Đã tự quyết" in MEMORY.md).
  static const String mapboxAccessToken = String.fromEnvironment(
    'MAPBOX_ACCESS_TOKEN',
    defaultValue: '',
  );
}
