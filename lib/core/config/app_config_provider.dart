import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config_models.dart';
import 'app_config_repository.dart';

class AppConfigState {
  const AppConfigState({
    this.config,
    this.isLoading = false,
    this.error,
    this.loaded = false,
  });

  final AppConfig? config;
  final bool isLoading;
  final String? error;

  /// true khi đã tải xong ít nhất 1 lần (dù thành công hay lỗi).
  final bool loaded;

  AppConfigState copyWith({
    AppConfig? config,
    bool? isLoading,
    String? error,
    bool? loaded,
  }) => AppConfigState(
    config: config ?? this.config,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    loaded: loaded ?? this.loaded,
  );
}

/// Tải cấu hình công khai 1 lần rồi giữ trong bộ nhớ.
/// Các màn hình khác (kiểm tra cập nhật, thông báo hệ thống, feature
/// flags) đọc từ đây thay vì gọi `/public/configs` riêng lẻ.
class AppConfigNotifier extends Notifier<AppConfigState> {
  @override
  AppConfigState build() {
    Future.microtask(load);
    return const AppConfigState(isLoading: true);
  }

  Future<void> load() async {
    if (state.loaded && state.config != null) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final config = await ref
          .read(appConfigRepositoryProvider)
          .getConfigs();
      state = state.copyWith(config: config, isLoading: false, loaded: true);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được cấu hình: $e',
        loaded: true,
      );
    }
  }

  /// Feature flag theo tên. Chưa tải được config → mặc định bật
  /// (tránh khóa nhầm tính năng khi mất mạng).
  bool isFeatureEnabled(String name) =>
      state.config?.isFeatureEnabled(name) ?? true;
}

final appConfigProvider =
    NotifierProvider<AppConfigNotifier, AppConfigState>(AppConfigNotifier.new);
