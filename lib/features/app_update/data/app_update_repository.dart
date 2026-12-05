import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config_models.dart';
import '../../../core/config/app_config_repository.dart';
import 'app_update_models.dart';

/// Kết quả 1 lần kiểm tra cập nhật.
class AppUpdateCheck {
  const AppUpdateCheck({
    required this.currentVersion,
    required this.minVersion,
    required this.status,
    this.announcement,
    this.error,
  });

  final String currentVersion;

  /// minVersion từ server (`/public/configs`). Rỗng = server không trả.
  final String minVersion;
  final UpdateStatus status;
  final String? announcement;
  final String? error;
}

abstract interface class AppUpdateRepository {
  /// Phiên bản app đang chạy (từ package_info_plus).
  Future<String> getCurrentVersion();

  /// So sánh với minVersion từ server.
  Future<AppUpdateCheck> checkForUpdate();
}

class DefaultAppUpdateRepository implements AppUpdateRepository {
  DefaultAppUpdateRepository(this._appConfigRepository);

  final AppConfigRepository _appConfigRepository;

  @override
  Future<String> getCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  @override
  Future<AppUpdateCheck> checkForUpdate() async {
    final current = await getCurrentVersion();
    AppConfig config;
    try {
      config = await _appConfigRepository.getConfigs();
    } catch (e) {
      return AppUpdateCheck(
        currentVersion: current,
        minVersion: '',
        status: UpdateStatus.unknown,
        error: 'Không kết nối được server để kiểm tra: $e',
      );
    }
    final minVersion = config.minVersion;
    if (minVersion.isEmpty) {
      return AppUpdateCheck(
        currentVersion: current,
        minVersion: '',
        status: UpdateStatus.unknown,
        announcement: config.announcement,
        error: 'Server chưa công bố phiên bản tối thiểu.',
      );
    }
    final status = compareVersions(current, minVersion) < 0
        ? UpdateStatus.updateRequired
        : UpdateStatus.upToDate;
    return AppUpdateCheck(
      currentVersion: current,
      minVersion: minVersion,
      status: status,
      announcement: config.announcement,
    );
  }
}

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>((ref) {
  return DefaultAppUpdateRepository(ref.watch(appConfigRepositoryProvider));
});
