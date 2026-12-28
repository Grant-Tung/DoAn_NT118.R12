import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/network/dio_client.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/auth/presentation/auth_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secure storage trong bộ nhớ (theo mẫu test/splash_session_restore_test.dart).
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

const _adminJson = {
  'id': 'u_admin',
  'email': 'admin_demo@admin.local',
  'displayName': 'Admin Demo',
  'username': 'admin_demo',
  'role': 'admin',
};

const _tungJson = {
  'id': 'u_tung',
  'email': 'tung@demo.local',
  'displayName': 'Tùng',
  'username': 'tung',
  'role': 'user',
};

/// Fake backend qua interceptor: chỉ chấp nhận đúng email + mật khẩu
/// demo1234; admin_demo@demo.local luôn 401 (đúng hành vi backend thật).
class _FakeBackend {
  _FakeBackend(this.attempts);

  final List<String> attempts;

  Interceptor get interceptor => InterceptorsWrapper(
    onRequest: (options, handler) {
      final path = options.path;
      if (path.endsWith('/v1/api/auth/login')) {
        final email = (options.data as Map?)?['email'] as String? ?? '';
        final password = (options.data as Map?)?['password'] as String? ?? '';
        attempts.add(email);
        Map<String, dynamic>? user;
        if (password == 'demo1234' && email == 'admin_demo@admin.local') {
          user = _adminJson;
        } else if (password == 'demo1234' && email == 'tung@demo.local') {
          user = _tungJson;
        }
        if (user == null) {
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 401,
                data: {'ok': false, 'message': 'invalid credentials'},
              ),
              type: DioExceptionType.badResponse,
            ),
          );
          return;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'accessToken': 'tok-$email',
              'refreshToken': 'ref-$email',
              'user': user,
            },
          ),
        );
        return;
      }
      if (path.endsWith('/v1/api/me/stars')) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {'balance': 0},
          ),
        );
        return;
      }
      if (path.endsWith('/v1/api/me/ai-credits')) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {'balance': 5},
          ),
        );
        return;
      }
      if (path.endsWith('/v1/api/users/me')) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: _adminJson,
          ),
        );
        return;
      }
      handler.next(options);
    },
  );
}

/// AuthRepository giả chỉ để kiểm tra thông báo lỗi thân thiện của
/// AuthNotifier: luôn throw DioException dài như backend thật trả về.
class _ThrowingAuthRepository implements AuthRepository {
  _ThrowingAuthRepository(this._error);

  final DioException _error;

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) async => throw _error;

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async => throw _error;

  @override
  Future<User> loginWithGoogle() async => throw _error;

  @override
  Future<User> loginWithApple() async => throw _error;

  @override
  Future<User?> restoreSession() async => null;

  @override
  Future<bool> hasStoredToken() async => false;

  @override
  Future<void> logout() async {}
}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);

  final AuthState _state;

  @override
  AuthState build() => _state;
}

DioException _longDioError({int? statusCode, DioExceptionType type =
    DioExceptionType.badResponse}) {
  final options = RequestOptions(path: '/v1/api/auth/login');
  return DioException(
    requestOptions: options,
    response: statusCode == null
        ? null
        : Response(requestOptions: options, statusCode: statusCode),
    type: type,
    // Mô phỏng raw DioException dài từng gây tràn 105px ở màn Auth.
    message:
        'DioException [bad response]: This exception was thrown because the '
        'response has a status code of $statusCode and the request failed '
        'with a very long server payload that used to overflow the login '
        'screen by 105 pixels when rendered raw in a fixed Column.',
  );
}

void main() {
  group('RemoteAuthRepository giữ role admin', () {
    late _InMemorySecureStorage storage;
    late DioClient dioClient;
    late RemoteAuthRepository repo;
    late List<String> attempts;

    setUp(() {
      storage = _InMemorySecureStorage();
      dioClient = DioClient(storage);
      attempts = <String>[];
      dioClient.dio.interceptors.add(_FakeBackend(attempts).interceptor);
      repo = RemoteAuthRepository(dioClient, storage);
    });

    test('login admin_demo (không @) → thử @demo.local rồi @admin.local, '
        'giữ role admin', () async {
      final user = await repo.loginWithEmail(
        email: 'admin_demo',
        password: 'demo1234',
      );
      expect(attempts, ['admin_demo@demo.local', 'admin_demo@admin.local']);
      expect(user.role, 'admin');
      expect(user.isAdmin, isTrue);
      expect(user.stars, 0);
      expect(user.aiCredits, 5);
    });

    test('login tung (không @) → chỉ thử @demo.local, role user', () async {
      final user = await repo.loginWithEmail(
        email: 'tung',
        password: 'demo1234',
      );
      expect(attempts, ['tung@demo.local']);
      expect(user.role, 'user');
      expect(user.isAdmin, isFalse);
    });

    test('login email đầy đủ admin_demo@admin.local → 1 lần thử', () async {
      final user = await repo.loginWithEmail(
        email: 'admin_demo@admin.local',
        password: 'demo1234',
      );
      expect(attempts, ['admin_demo@admin.local']);
      expect(user.isAdmin, isTrue);
    });

    test('sai mật khẩu (username) → 401 cả 2 domain rồi throw', () async {
      await expectLater(
        () => repo.loginWithEmail(email: 'tung', password: 'sai'),
        throwsA(isA<DioException>()),
      );
      expect(attempts, ['tung@demo.local', 'tung@admin.local']);
    });

    test('sai mật khẩu (email đầy đủ) → chỉ 1 lần thử rồi throw', () async {
      await expectLater(
        () => repo.loginWithEmail(
          email: 'tung@demo.local',
          password: 'sai',
        ),
        throwsA(isA<DioException>()),
      );
      expect(attempts, ['tung@demo.local']);
    });

    test('restoreSession giữ role admin', () async {
      await storage.saveTokens(
        accessToken: 'tok-admin',
        refreshToken: 'ref-admin',
      );
      final user = await repo.restoreSession();
      expect(user, isNotNull);
      expect(user!.role, 'admin');
      expect(user.isAdmin, isTrue);
    });
  });

  group('Cài đặt hiện mục Quản trị theo role', () {
    Future<SharedPreferences> prefs() async {
      SharedPreferences.setMockInitialValues({});
      return SharedPreferences.getInstance();
    }

    Widget wrap(User? user, SharedPreferences p) => ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(p),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(AuthState(user: user)),
        ),
      ],
      child: MaterialApp(locale: const Locale('vi'), supportedLocales: AppStrings.supportedLocales, localizationsDelegates: GlobalMaterialLocalizations.delegates, home: const SettingsScreen()),
    );

    testWidgets('admin thấy mục Quản trị', (tester) async {
      final p = await prefs();
      await tester.pumpWidget(
        wrap(
          const User(
            id: 'u_admin',
            email: 'admin_demo@admin.local',
            displayName: 'Admin Demo',
            username: 'admin_demo',
            role: 'admin',
          ),
          p,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản'), findsOneWidget);
      expect(find.text('Quản trị địa điểm'), findsOneWidget);
    });

    testWidgets('user thường không thấy mục Quản trị', (tester) async {
      final p = await prefs();
      await tester.pumpWidget(
        wrap(
          const User(
            id: 'u_tung',
            email: 'tung@demo.local',
            displayName: 'Tùng',
            username: 'tung',
          ),
          p,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quản trị địa điểm'), findsNothing);
    });
  });

  group('AuthNotifier rút gọn lỗi dài', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    Future<AuthState> loginWithError(DioException error) async {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(
            _ThrowingAuthRepository(error),
          ),
        ],
      );
      addTearDown(container.dispose);
      final ok = await container
          .read(authProvider.notifier)
          .login('tung', 'sai');
      expect(ok, isFalse);
      return container.read(authProvider);
    }

    test('401 → câu ngắn, không chứa DioException', () async {
      final state = await loginWithError(
        _longDioError(statusCode: 401),
      );
      expect(state.errorMessage, 'Đăng nhập thất bại: sai tài khoản hoặc mật khẩu.');
      expect(state.errorMessage, isNot(contains('DioException')));
      expect(state.errorMessage!.length, lessThan(80));
    });

    test('lỗi kết nối → câu ngắn thân thiện', () async {
      final state = await loginWithError(
        _longDioError(type: DioExceptionType.connectionError),
      );
      expect(
        state.errorMessage,
        'Đăng nhập thất bại: không kết nối được máy chủ.',
      );
      expect(state.errorMessage, isNot(contains('DioException')));
    });
  });

  group('Màn Auth không tràn với lỗi dài ở 360×800', () {
    // Mô phỏng đúng lỗi raw dài từng gây BOTTOM OVERFLOWED BY 105 PIXELS:
    // kể cả khi provider đã rút gọn, màn hình vẫn phải cuộn được thay vì tràn.
    const longRawError =
        'Đăng nhập thất bại: DioException [bad response]: This exception was '
        'thrown because the response has a status code of 401 and the request '
        'failed with a very long server payload that used to overflow the '
        'login screen by 105 pixels when rendered raw in a fixed Column '
        'without any scroll view wrapping it. DioException DioException.';

    testWidgets('lỗi dài không tràn ở viewport 360×800', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(
              () => _FakeAuthNotifier(
                const AuthState(errorMessage: longRawError),
              ),
            ),
          ],
          child: const MaterialApp(home: AuthScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(longRawError), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('không lỗi vẫn render bình thường ở 360×800', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(
              () => _FakeAuthNotifier(const AuthState()),
            ),
          ],
          child: const MaterialApp(home: AuthScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('TravelPlanner'), findsOneWidget);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
