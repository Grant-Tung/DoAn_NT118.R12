import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';

/// Secure storage trong bộ nhớ; mỗi "lần mở app" dùng một instance
/// rỗng mới để mô phỏng secure storage hỏng/mất key sau khi cài lại —
/// phiên bền trong SharedPreferences phải tự cứu được.
class _InMemorySecureStorage implements SecureStorageService {
  String? _access;
  String? _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }
}

ProviderContainer _container(SharedPreferences prefs) {
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
      authRepositoryProvider.overrideWith(
        (ref) => MockAuthRepository(_InMemorySecureStorage()),
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'đăng nhập 1 chạm -> mở lại app vào thẳng tài khoản, dữ liệu local còn nguyên',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      // Lần mở đầu: đăng nhập 1 chạm (Google) vào Công Tùng.
      final first = _container(prefs);
      final ok = await first.read(authProvider.notifier).loginWithGoogle();
      expect(ok, isTrue);
      expect(first.read(authProvider).user?.username, 'congtung.di');

      // Người dùng tạo dữ liệu local trong phiên này.
      final store = LocalDemoStore(prefs: prefs);
      await store.upsert(LocalDemoStore.tripsKey, {
        'id': 'usr_1',
        'title': 'Chuyến của tôi',
      });
      await store.upsert(LocalDemoStore.postsKey, {
        'id': 'usr_2',
        'text': 'Bài của tôi',
      });
      first.dispose();

      // "Thoát app một lúc" rồi mở lại: container mới, secure storage
      // trống trơn, chỉ còn SharedPreferences.
      final second = _container(prefs);
      final restored = second.read(authProvider);
      expect(restored.isAuthenticated, isTrue);
      expect(restored.user?.displayName, 'Công Tùng');
      expect(restored.user?.username, 'congtung.di');

      // Khôi phục qua repository lỗi/không token cũng không đẩy về login.
      await second.read(authProvider.notifier).restoreSession();
      expect(second.read(authProvider).user?.username, 'congtung.di');

      // Dữ liệu local còn nguyên sau khởi động lại.
      final trips = await LocalDemoStore(
        prefs: prefs,
      ).readList(LocalDemoStore.tripsKey);
      expect(trips.single['title'], 'Chuyến của tôi');
      final posts = await LocalDemoStore(
        prefs: prefs,
      ).readList(LocalDemoStore.postsKey);
      expect(posts.single['text'], 'Bài của tôi');
      second.dispose();
    },
  );

  test('chỉ đăng xuất mới xóa phiên bền', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final first = _container(prefs);
    await first.read(authProvider.notifier).loginWithApple();
    expect(prefs.getString('session_user_json'), isNotNull);
    await first.read(authProvider.notifier).logout();
    expect(prefs.getString('session_user_json'), isNull);
    first.dispose();

    final second = _container(prefs);
    expect(second.read(authProvider).isAuthenticated, isFalse);
    second.dispose();
  });

  test('phiên bền tự vá cờ onboarding/legal ở splash', () async {
    // Có phiên nhưng cờ onboarding/legal bị mất: splash phải vào thẳng
    // /home (logic tự vá nằm trong SplashScreen._bootstrap, ở đây kiểm
    // tra tiền điều kiện: auth có user ngay từ build()).
    SharedPreferences.setMockInitialValues({
      'session_user_json': jsonEncode({
        'id': 'u_mock_01',
        'email': 'congtung@travelplanner.app',
        'displayName': 'Công Tùng',
        'username': 'congtung.di',
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final container = _container(prefs);
    expect(container.read(authProvider).user, isNotNull);
    expect(PrefsService(prefs).onboardingDone, isFalse);
    container.dispose();
  });
}
