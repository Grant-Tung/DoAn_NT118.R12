import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs_service.dart';
import '../../notifications/application/device_provider.dart';
import '../data/auth_repository.dart';
import '../data/user_model.dart';

class AuthState {
  const AuthState({
    this.user,
    this.isGuest = false,
    this.isLoading = false,
    this.errorMessage,
  });

  final User? user;
  final bool isGuest;
  final bool isLoading;
  final String? errorMessage;

  bool get isAuthenticated => user != null || isGuest;

  AuthState copyWith({
    User? user,
    bool? isGuest,
    bool? isLoading,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isGuest: isGuest ?? this.isGuest,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Rút gọn lỗi auth thành câu ngắn thân thiện — KHÔNG hiện raw
/// DioException (dài nhiều dòng, từng gây BOTTOM OVERFLOWED BY 105 PIXELS
/// ở màn Auth). Màn Auth còn được bọc scroll để
/// không tràn ở mọi kích thước (xem auth_screen.dart).
String _friendlyAuthError(Object e, String action) {
  if (e is DioException) {
    final status = e.response?.statusCode;
    if (status == 401) return '$action thất bại: sai tài khoản hoặc mật khẩu.';
    if (status == 403) return '$action thất bại: tài khoản không có quyền.';
    if (status != null && status >= 500) {
      return '$action thất bại: máy chủ đang lỗi, thử lại sau.';
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return '$action thất bại: không kết nối được máy chủ.';
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.transformTimeout:
        return '$action thất bại. Vui lòng thử lại.';
    }
  }
  return '$action thất bại. Vui lòng thử lại.';
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final prefs = ref.read(prefsServiceProvider);
    if (prefs.skippedLogin) {
      return const AuthState(isGuest: true);
    }
    return const AuthState();
  }

  Future<void> restoreSession() async {
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      if (user != null) {
        state = AuthState(user: user);
        return;
      }
    } catch (_) {
      // Không throw — splash vẫn điều hướng được (xem fallback dưới).
    }
    // Khôi phục thất bại (backend không reachable / timeout / token
    // lỗi) nhưng còn token lưu local: vào chế độ khách tạm để app
    // không kẹt ở splash; feed sẽ tự hiện cache/lỗi của nó. Không có
    // token thì giữ nguyên state (splash đưa về /auth).
    try {
      final hasToken = await ref.read(authRepositoryProvider).hasStoredToken();
      if (hasToken) {
        state = const AuthState(isGuest: true);
      }
    } catch (_) {}
  }

  Future<void> refreshUser() async {
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      if (user != null) {
        state = AuthState(user: user);
      }
    } catch (_) {}
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .loginWithEmail(email: email, password: password);
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      state = AuthState(user: user);
      // /devices: thử đăng ký push sau khi đăng nhập. App chưa có
      // FCM token nên hiện tại bỏ qua êm (trạng thái "thông báo đẩy chưa
      // thiết lập") — xem DeviceRegistrationNotifier.registerAfterLogin.
      await ref.read(deviceRegistrationProvider.notifier).registerAfterLogin();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyAuthError(e, 'Đăng nhập'),
      );
      return false;
    }
  }

  Future<bool> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .registerWithEmail(
            displayName: displayName,
            email: email,
            password: password,
          );
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      state = AuthState(user: user);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyAuthError(e, 'Đăng ký'),
      );
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).loginWithGoogle();
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      state = AuthState(user: user);
      // /devices: như login email (chưa có FCM token -> bỏ qua êm).
      await ref.read(deviceRegistrationProvider.notifier).registerAfterLogin();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyAuthError(e, 'Đăng nhập Google'),
      );
      return false;
    }
  }

  Future<bool> loginWithApple() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).loginWithApple();
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      state = AuthState(user: user);
      await ref.read(deviceRegistrationProvider.notifier).registerAfterLogin();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyAuthError(e, 'Đăng nhập Apple'),
      );
      return false;
    }
  }

  Future<void> skipLogin() async {
    await ref.read(prefsServiceProvider).setSkippedLogin(true);
    state = const AuthState(isGuest: true);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    await ref.read(prefsServiceProvider).setSkippedLogin(false);
    state = const AuthState();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
