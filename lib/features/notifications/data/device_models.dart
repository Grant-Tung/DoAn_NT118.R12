/// Thiết bị đã đăng ký nhận push — khớp `DeviceOut` backend
/// (`POST /v1/api/devices/`, `DELETE /v1/api/devices/{id}`,
/// `GET /v1/api/notifications/devices`).
class DeviceInfo {
  const DeviceInfo({
    required this.id,
    required this.userId,
    required this.fcmToken,
    required this.platform,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String fcmToken;
  final String platform;
  final DateTime? createdAt;

  factory DeviceInfo.fromJson(Map<String, dynamic> json) => DeviceInfo(
    id: json['id'] as String? ?? '',
    userId: json['userId'] as String? ?? '',
    fcmToken: json['fcmToken'] as String? ?? '',
    platform: json['platform'] as String? ?? 'android',
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}
