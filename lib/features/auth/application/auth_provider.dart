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
      final hasToken =
          await ref.read(authRepositoryProvider).hasStoredToken();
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
      // §7.1 /devices: thử đăng ký push sau khi đăng nhập. App chưa có
      // FCM token nên hiện tại bỏ qua êm (trạng thái "thông báo đẩy chưa
      // thiết lập") — xem DeviceRegistrationNotifier.registerAfterLogin.
      await ref
          .read(deviceRegistrationProvider.notifier)
          .registerAfterLogin();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đăng nhập thất bại: $e',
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
        errorMessage: 'Đăng ký thất bại: $e',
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
      // §7.1 /devices: như login email (chưa có FCM token -> bỏ qua êm).
      await ref
          .read(deviceRegistrationProvider.notifier)
          .registerAfterLogin();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đăng nhập Google thất bại: $e',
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
