import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_models.dart';
import '../data/device_repository.dart';

/// Trạng thái đăng ký thiết bị nhận push.
///
/// App CHƯA có Firebase/FCM nên chưa có token push thật — xem ghi chú ở
/// [DeviceRepository]. Trạng thái mặc định là [DeviceRegistrationStatus
/// .notConfigured] với thông điệp "Thông báo đẩy chưa thiết lập", KHÔNG
/// giả vờ đã đăng ký push thành công.
enum DeviceRegistrationStatus {
  /// Chưa thiết lập push (chưa có FCM token) — trạng thái mặc định.
  notConfigured,

  /// Đã đăng ký thiết bị lên server.
  registered,

  /// Đăng ký lỗi (vd: mất mạng, server 4xx/5xx).
  error,
}

class DeviceRegistrationState {
  const DeviceRegistrationState({
    this.status = DeviceRegistrationStatus.notConfigured,
    this.device,
    this.message = 'Thông báo đẩy chưa thiết lập',
    this.registeredDevices = const [],
  });

  final DeviceRegistrationStatus status;
  final DeviceInfo? device;

  /// Thông điệp hiển thị cho user (vd: "Thông báo đẩy chưa thiết lập").
  final String message;
  final List<DeviceInfo> registeredDevices;

  DeviceRegistrationState copyWith({
    DeviceRegistrationStatus? status,
    DeviceInfo? device,
    String? message,
    List<DeviceInfo>? registeredDevices,
  }) => DeviceRegistrationState(
    status: status ?? this.status,
    device: device ?? this.device,
    message: message ?? this.message,
    registeredDevices: registeredDevices ?? this.registeredDevices,
  );
}

class DeviceRegistrationNotifier extends Notifier<DeviceRegistrationState> {
  @override
  DeviceRegistrationState build() => const DeviceRegistrationState();

  /// Gọi sau khi đăng nhập thành công (xem `AuthNotifier.login`).
  ///
  /// [fcmToken] hiện luôn là `null` vì app chưa nối Firebase/FCM — khi
  /// đó bỏ qua êm, giữ trạng thái "thông báo đẩy chưa thiết lập". Khi
  /// sau này có FCM, truyền token thật vào đây là đăng ký lên server.
  Future<void> registerAfterLogin({String? fcmToken}) async {
    final token = fcmToken;
    if (token == null || token.isEmpty) {
      // Không có token push -> không gọi server, không báo lỗi giả.
      state = state.copyWith(
        status: DeviceRegistrationStatus.notConfigured,
        message: 'Thông báo đẩy chưa thiết lập',
      );
      return;
    }
    try {
      final device = await ref
          .read(deviceRepositoryProvider)
          .registerDevice(fcmToken: token);
      state = state.copyWith(
        status: DeviceRegistrationStatus.registered,
        device: device,
        message: 'Đã đăng ký nhận thông báo đẩy trên thiết bị này',
      );
    } catch (e) {
      state = state.copyWith(
        status: DeviceRegistrationStatus.error,
        message: 'Không đăng ký được thông báo đẩy: $e',
      );
    }
  }

  /// Hủy đăng ký thiết bị hiện tại (nếu đã đăng ký).
  Future<void> unregister() async {
    final device = state.device;
    if (device == null) return;
    try {
      await ref.read(deviceRepositoryProvider).unregisterDevice(device.id);
      state = const DeviceRegistrationState();
    } catch (e) {
      state = state.copyWith(
        status: DeviceRegistrationStatus.error,
        message: 'Không hủy đăng ký được: $e',
      );
    }
  }

  /// Tải danh sách thiết bị đã đăng ký (`GET /notifications/devices`).
  Future<void> loadRegisteredDevices() async {
    try {
      final devices = await ref
          .read(deviceRepositoryProvider)
          .listRegisteredDevices();
      state = state.copyWith(registeredDevices: devices);
    } catch (_) {
      // Không chặn luồng chính khi chỉ là danh sách thiết bị.
    }
  }
}

final deviceRegistrationProvider =
    NotifierProvider<DeviceRegistrationNotifier, DeviceRegistrationState>(
      DeviceRegistrationNotifier.new,
    );
