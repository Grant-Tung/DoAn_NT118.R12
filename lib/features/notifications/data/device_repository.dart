import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'device_models.dart';

/// Đăng ký / hủy đăng ký thiết bị nhận push (`/v1/api/devices`).
///
/// GIỚI HẠN (ghi rõ, không giả vờ): app CHƯA có Firebase/FCM setup nên
/// không có token push thật. `registerDevice` chỉ gọi server khi đã có
/// token (vd: sau này nối `firebase_messaging`); khi chưa có token thì
/// provider bỏ qua êm và báo trạng thái "thông báo đẩy chưa thiết lập".
/// Backend: `POST /` nhận `{fcmToken, platform}` (platform mặc định
/// "android"); trùng `fcm_token` của cùng user thì trả lại bản ghi cũ.
abstract interface class DeviceRepository {
  /// Đăng ký 1 thiết bị. Trả về bản ghi server tạo (hoặc bản ghi cũ nếu
  /// trùng token).
  Future<DeviceInfo> registerDevice({
    required String fcmToken,
    String platform = 'android',
  });

  /// Hủy đăng ký thiết bị theo id.
  Future<void> unregisterDevice(String deviceId);

  /// Danh sách thiết bị đã đăng ký của tôi
  /// (`GET /v1/api/notifications/devices`, §7.2).
  Future<List<DeviceInfo>> listRegisteredDevices();
}

List<DeviceInfo> _parseDevices(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(DeviceInfo.fromJson)
      .toList();
}

class MockDeviceRepository implements DeviceRepository {
  final List<DeviceInfo> _devices = [];

  @override
  Future<DeviceInfo> registerDevice({
    required String fcmToken,
    String platform = 'android',
  }) async {
    final existing = _devices.where((d) => d.fcmToken == fcmToken).toList();
    if (existing.isNotEmpty) return existing.first;
    final device = DeviceInfo(
      id: 'dev_mock_${_devices.length + 1}',
      userId: 'me',
      fcmToken: fcmToken,
      platform: platform,
      createdAt: DateTime.now(),
    );
    _devices.add(device);
    return device;
  }

  @override
  Future<void> unregisterDevice(String deviceId) async {
    _devices.removeWhere((d) => d.id == deviceId);
  }

  @override
  Future<List<DeviceInfo>> listRegisteredDevices() async =>
      List.of(_devices);
}

class RemoteDeviceRepository implements DeviceRepository {
  RemoteDeviceRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<DeviceInfo> registerDevice({
    required String fcmToken,
    String platform = 'android',
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.devices}/',
      data: {'fcmToken': fcmToken, 'platform': platform},
    );
    return DeviceInfo.fromJson(res.data ?? const {});
  }

  @override
  Future<void> unregisterDevice(String deviceId) async {
    await _dioClient.dio.delete<Map<String, dynamic>>(
      '${ApiConfig.devices}/$deviceId',
    );
  }

  @override
  Future<List<DeviceInfo>> listRegisteredDevices() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.notificationsDevices,
      queryParameters: const {'limit': 50},
    );
    return _parseDevices(res.data);
  }
}

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  if (EnvConfig.useMock) return MockDeviceRepository();
  return RemoteDeviceRepository(ref.watch(dioClientProvider));
});
