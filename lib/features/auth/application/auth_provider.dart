import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/offline_cache.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../core/storage/prefs_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../chat/application/chat_provider.dart';
import '../../explore/application/review_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../notifications/application/device_provider.dart';
import '../../notifications/application/notifications_provider.dart';
import '../../saved_items/application/saved_items_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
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
    if (status == 429) {
      return '$action thất bại: thử quá nhiều lần, vui lòng chờ 1 phút.';
    }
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
    // Khôi phục phiên bền ngay từ SharedPreferences: mở lại app sau khi
    // hệ thống giết tiến trình là vào thẳng tài khoản cũ, không phụ
    // thuộc secure storage (dễ hỏng khi cài lại app / ColorOS dọn key).
    final restored = _userFromPrefs(prefs.sessionUserJson);
    if (restored != null) {
      _syncLocalScope(restored);
      return AuthState(user: restored);
    }
    _syncLocalScope(null);
    if (prefs.skippedLogin) {
      return const AuthState(isGuest: true);
    }
    return const AuthState();
  }

  void _syncLocalScope(User? user) {
    LocalDemoStore.setActiveUser(
      userId: user?.id,
      username: user?.username,
      displayName: user?.displayName,
    );
  }

  static User? _userFromPrefs(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded['id'] is String) {
        return User.fromJson(decoded);
      }
    } catch (_) {
      // JSON hỏng thì coi như chưa có phiên, splash đưa về đăng nhập.
    }
    return null;
  }

  /// Lưu phiên bền sau mỗi lần đăng nhập/khôi phục thành công.
  Future<void> _persistSession(User user) async {
    try {
      await ref
          .read(prefsServiceProvider)
          .setSessionUserJson(jsonEncode(user.toJson()));
    } catch (_) {}
  }

  Future<void> restoreSession() async {
    final repo = ref.read(authRepositoryProvider);

    try {
      final user = await repo.restoreSession();

      if (user != null) {
        final changed = state.user?.id != user.id;
        _syncLocalScope(user);
        state = AuthState(user: user);
        await _persistSession(user);
        if (changed) _invalidateUserScopedProviders();
        return;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await ref.read(secureStorageProvider).clearTokens();
        await ref.read(prefsServiceProvider).setSessionUserJson(null);
        await ref.read(prefsServiceProvider).setSkippedLogin(false);
        state = const AuthState();
        return;
      }
    } catch (_) {}

    final hasToken = await repo.hasStoredToken();

    if (repo is RemoteAuthRepository && !hasToken) {
      await ref.read(prefsServiceProvider).setSessionUserJson(null);

      if (state.user != null) {
        await ref.read(prefsServiceProvider).setSkippedLogin(false);
        state = const AuthState();
      }
      return;
    }

    if (state.user != null) return;

    if (hasToken) {
      state = const AuthState(isGuest: true);
    }
  }

  Future<void> refreshUser() async {
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      if (user != null) {
        state = AuthState(user: user);
      }
    } catch (_) {}
  }

  /// Làm mới các provider phụ thuộc tài khoản khi đăng nhập / đăng xuất
  /// để không bị dính dữ liệu (tin nhắn, cache...) của tài khoản trước.
  ///
  /// KHÔNG invalidate `tripListProvider` / `profileProvider` ở đây:
  /// cả hai đều (trực tiếp hoặc qua `tripRepositoryProvider`) `ref.watch`
  /// chính `authProvider`, nên AuthNotifier invalidate chúng tạo vòng
  /// phụ thuộc và crash `CircularDependencyError` khi đăng xuất (nút
  /// Đăng xuất không chuyển được về màn Đăng nhập). Chúng tự rebuild
  /// khi user id đổi: profile về state rỗng rồi tải lại, danh sách trip
  /// về rỗng rồi tải lại theo repository của tài khoản mới — dữ liệu
  /// người dùng cũ vẫn được dọn, đổi tài khoản vẫn sạch.
  void _invalidateUserScopedProviders() {
    unawaited(OfflineCache.instance.clearAll());
    ref.invalidate(walletProvider);
    ref.invalidate(chatProvider);
    ref.invalidate(feedProvider);
    ref.invalidate(myReviewsProvider);
    ref.invalidate(savedItemsProvider);
    ref.invalidate(notificationsProvider);
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .loginWithEmail(email: email, password: password);
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      await _persistSession(user);
      _syncLocalScope(user);
      state = AuthState(user: user);
      _invalidateUserScopedProviders();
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
      await _persistSession(user);
      _syncLocalScope(user);
      state = AuthState(user: user);
      _invalidateUserScopedProviders();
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
      await _persistSession(user);
      _syncLocalScope(user);
      state = AuthState(user: user);
      _invalidateUserScopedProviders();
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
      await _persistSession(user);
      _syncLocalScope(user);
      state = AuthState(user: user);
      _invalidateUserScopedProviders();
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
    try {
      await ref
          .read(authRepositoryProvider)
          .logout()
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Luôn cho phép đăng xuất local kể cả khi server/storage lỗi.
    }
    try {
      await ref.read(prefsServiceProvider).setSkippedLogin(false);
      await ref.read(prefsServiceProvider).setSessionUserJson(null);
    } catch (_) {}
    _syncLocalScope(null);
    state = const AuthState();
    _invalidateUserScopedProviders();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
