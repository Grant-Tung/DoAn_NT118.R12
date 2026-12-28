import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/profile/application/profile_provider.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';

/// Hồi quy BLOCKER đăng xuất crash `CircularDependencyError`:
/// AuthNotifier từng invalidate `tripListProvider` (watch auth qua
/// `tripRepositoryProvider`) và `profileProvider` (watch auth trực
/// tiếp) ngay trong lúc đổi state auth, tạo vòng phụ thuộc nên nút
/// Đăng xuất không chuyển được về màn Đăng nhập.
///
/// Điều kiện tái hiện: trip/profile phải ĐÃ được dựng (có listener)
/// trước khi đăng nhập/đăng xuất — container chưa đọc chúng thì
/// không crash, đó là lý do test đăng xuất cũ không bắt được lỗi.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'đăng xuất khi trip/profile đã dựng: không crash, dọn state cũ, '
    'đăng nhập tài khoản khác được',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
          authRepositoryProvider.overrideWith(
            (ref) => MockAuthRepository(_InMemorySecureStorage()),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Dựng sẵn các provider phụ thuộc auth như khi đang ở trong app
      // (tab Chuyến đi / Hồ sơ đã mở) rồi mới đăng nhập.
      final tripSub = container.listen(tripListProvider, (_, _) {});
      final profileSub = container.listen(profileProvider, (_, _) {});
      addTearDown(tripSub.close);
      addTearDown(profileSub.close);

      final loginOk = await container
          .read(authProvider.notifier)
          .loginWithGoogle();
      expect(loginOk, isTrue);
      expect(container.read(authProvider).user?.username, 'congtung.di');

      // Chờ trip/profile tải xong để chắc chắn đang có dữ liệu
      // của tài khoản cũ trong state.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(container.read(tripListProvider), isNotEmpty);
      expect(container.read(profileProvider).profile, isNotNull);

      // Hành động từng crash CircularDependencyError.
      await container.read(authProvider.notifier).logout();

      // Về trạng thái chưa đăng nhập (router/settings đưa về /auth),
      // phiên bền đã xóa, state người dùng cũ đã dọn: trip rỗng,
      // profile reset (đang tải lại, chưa có hồ sơ cũ).
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(container.read(authProvider).user, isNull);
      expect(prefs.getString('session_user_json'), isNull);
      expect(container.read(tripListProvider), isEmpty);
      expect(container.read(profileProvider).profile, isNull);

      // Đổi tài khoản: đăng nhập lại bằng tài khoản khác không crash.
      final reloginOk = await container
          .read(authProvider.notifier)
          .login('kim@demo.local', 'demo1234');
      expect(reloginOk, isTrue);
      expect(container.read(authProvider).user?.username, 'kim');
    },
  );
}
