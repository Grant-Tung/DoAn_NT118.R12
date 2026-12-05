import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_update_models.dart';
import '../data/app_update_repository.dart';

class AppUpdateState {
  const AppUpdateState({
    this.check,
    this.isLoading = false,
  });

  final AppUpdateCheck? check;
  final bool isLoading;

  AppUpdateState copyWith({AppUpdateCheck? check, bool? isLoading}) =>
      AppUpdateState(
        check: check ?? this.check,
        isLoading: isLoading ?? this.isLoading,
      );
}

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  @override
  AppUpdateState build() {
    Future.microtask(check);
    return const AppUpdateState(isLoading: true);
  }

  Future<void> check() async {
    state = state.copyWith(isLoading: true);
    try {
      final result = await ref
          .read(appUpdateRepositoryProvider)
          .checkForUpdate();
      state = state.copyWith(check: result, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        check: AppUpdateCheck(
          currentVersion: '',
          minVersion: '',
          status: UpdateStatus.unknown,
          error: 'Không kiểm tra được cập nhật: $e',
        ),
        isLoading: false,
      );
    }
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(AppUpdateNotifier.new);
