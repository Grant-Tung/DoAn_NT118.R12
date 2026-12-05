import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_config.dart';
import 'app_config_models.dart';
import 'env_config.dart';
import '../network/dio_client.dart';

abstract interface class AppConfigRepository {
  /// Lấy cấu hình công khai từ server (không cần đăng nhập).
  Future<AppConfig> getConfigs();
}

class MockAppConfigRepository implements AppConfigRepository {
  @override
  Future<AppConfig> getConfigs() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return const AppConfig(
      minVersion: '1.0.0',
      features: {'aiTrip': true, 'marketplace': true, 'quests': true},
      note: 'Mock — cấu hình mẫu (chưa có dữ liệu thật từ server)',
    );
  }
}

class RemoteAppConfigRepository implements AppConfigRepository {
  RemoteAppConfigRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<AppConfig> getConfigs() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.publicConfigs,
    );
    return AppConfig.fromJson(res.data ?? const {});
  }
}

final appConfigRepositoryProvider = Provider<AppConfigRepository>((ref) {
  // Endpoint public không cần đăng nhập, nhưng khi chạy mock (không có
  // base URL) vẫn dùng Mock để tránh gọi mạng.
  if (EnvConfig.useMock) return MockAppConfigRepository();
  return RemoteAppConfigRepository(ref.watch(dioClientProvider));
});
