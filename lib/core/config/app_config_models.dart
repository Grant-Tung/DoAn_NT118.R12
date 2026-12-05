/// Cấu hình công khai từ server: `GET /v1/api/public/configs`
/// (`backend/app/routers/system.py`).
/// Backend hiện trả MOCK: minVersion "1.0.0", features
/// {aiTrip, marketplace, quests}, announcement null.
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class AppConfig {
  const AppConfig({
    this.minVersion = '',
    this.features = const {},
    this.announcement,
    this.note,
  });

  /// Phiên bản tối thiểu bắt buộc (so sánh semver ở app_update).
  final String minVersion;

  /// Feature flags theo tên, ví dụ {'aiTrip': true}.
  final Map<String, bool> features;

  /// Thông báo hệ thống (null = không có).
  final String? announcement;

  /// Ghi chú từ server (chỉ có ở bản MOCK hiện tại).
  final String? note;

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'];
    final features = <String, bool>{};
    if (rawFeatures is Map) {
      for (final entry in rawFeatures.entries) {
        final value = entry.value;
        if (value is bool) features[entry.key.toString()] = value;
      }
    }
    return AppConfig(
      minVersion: json['minVersion'] as String? ?? '',
      features: features,
      announcement: json['announcement'] as String?,
      note: json['note'] as String?,
    );
  }

  /// true khi flag có trong map và bằng true.
  /// Flag không có trong map = không rõ → mặc định bật (tránh khóa
  /// nhầm tính năng khi server cũ chưa trả flag đó).
  bool isFeatureEnabled(String name) => features[name] ?? true;

  bool get hasAnnouncement =>
      announcement != null && announcement!.trim().isNotEmpty;
}
