import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/network/dio_client.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/onboarding/presentation/splash_screen.dart';
import 'package:travelplanner/shared/widgets/radar_loader.dart';
import 'package:travelplanner/shared/widgets/grunt_mascot.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secure storage trong bộ nhớ (theo mẫu test/live_backend_e2e_test.dart).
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

const _userJson = {
  'id': 'u1',
  'email': 'tung@demo.local',
  'displayName': 'Tung',
  'username': 'tung',
};

void main() {
  group('7a — RemoteAuthRepository.restoreSession không treo', () {
    late _InMemorySecureStorage storage;
    late DioClient dioClient;
    late RemoteAuthRepository repo;

    setUp(() {
      storage = _InMemorySecureStorage();
      dioClient = DioClient(storage);
      repo = RemoteAuthRepository(dioClient, storage);
    });

    test('Dio throw (backend down) → trả null, không throw', () async {
      await storage.saveTokens(
        accessToken: 'token-cu',
        refreshToken: 'refresh-cu',
      );
      dioClient.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.connectionTimeout,
            ),
          ),
        ),
      );
      final result = await repo.restoreSession();
      expect(result, isNull);
      // Token đã lưu KHÔNG bị xóa.
      expect(await storage.getAccessToken(), 'token-cu');
    });

    test('Dio treo mãi → trả null sau ~5s (không chờ timeout Dio 15s)',
        () async {
      await storage.saveTokens(
        accessToken: 'token-cu',
        refreshToken: 'refresh-cu',
      );
      dioClient.dio.interceptors.add(
        InterceptorsWrapper(
          // Không gọi handler.next/resolve/reject → request treo mãi.
          onRequest: (options, handler) {},
        ),
      );
      final stopwatch = Stopwatch()..start();
      final result = await repo.restoreSession();
      stopwatch.stop();
      expect(result, isNull);
      expect(stopwatch.elapsed.inSeconds, greaterThanOrEqualTo(4));
      expect(stopwatch.elapsed.inSeconds, lessThan(10));
      expect(await storage.getAccessToken(), 'token-cu');
    });

    test('không có token → trả null ngay, không gọi mạng', () async {
      var called = false;
      dioClient.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            called = true;
            handler.next(options);
          },
        ),
      );
      final result = await repo.restoreSession();
      expect(result, isNull);
      expect(called, isFalse);
    });

    test('backend trả user → trả đúng user', () async {
      await storage.saveTokens(
        accessToken: 'token-cu',
        refreshToken: 'refresh-cu',
      );
      dioClient.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              data: Map<String, dynamic>.from(_userJson),
            ),
          ),
        ),
      );
      final result = await repo.restoreSession();
      expect(result, isNotNull);
      expect(result!.username, 'tung');
    });
  });

  group('7a+7b — SplashScreen', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'legal_accepted': true,
      });
      prefs = await SharedPreferences.getInstance();
    });

    GoRouter router() => GoRouter(
          initialLocation: '/splash',
          routes: [
            GoRoute(
              path: '/splash',
              builder: (_, __) => const SplashScreen(),
            ),
            GoRoute(
              path: '/onboarding',
              builder: (_, __) => const _Dummy('ONBOARDING SCREEN'),
            ),
            GoRoute(
              path: '/legal',
              builder: (_, __) => const _Dummy('LEGAL SCREEN'),
            ),
            GoRoute(
              path: '/auth',
              builder: (_, __) => const _Dummy('AUTH SCREEN'),
            ),
            GoRoute(
              path: '/home',
              builder: (_, __) => const _Dummy('HOME SCREEN'),
            ),
          ],
        );

    Future<void> pumpSplash(
      WidgetTester tester,
      AuthRepository repo,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp.router(routerConfig: router()),
        ),
      );
      await tester.pump();
    }

    testWidgets('hiện Grunt + TravelPlanner trên splash',
        (tester) async {
      await pumpSplash(
        tester,
        _FakeAuthRepo(restoreResult: null),
      );
      expect(find.byType(GruntMascot), findsOneWidget);
      expect(find.text('TravelPlanner'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(RadarLoader), findsNothing);
      expect(
        find.text('Đồng hành cùng bạn khám phá thế giới'),
        findsOneWidget,
      );
      // Cho bootstrap chạy hết (delay 900ms) để không còn Timer treo
      // khi test kết thúc.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    });

    testWidgets('restore lỗi + không token → về /auth', (tester) async {
      await pumpSplash(
        tester,
        _FakeAuthRepo(restoreThrows: true, storedToken: false),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('AUTH SCREEN'), findsOneWidget);
    });

    testWidgets('restore lỗi + có token → fallback khách, về /home',
        (tester) async {
      await pumpSplash(
        tester,
        _FakeAuthRepo(restoreThrows: true, storedToken: true),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('HOME SCREEN'), findsOneWidget);
    });

    testWidgets('restore trả user → về /home', (tester) async {
      await pumpSplash(
        tester,
        _FakeAuthRepo(
          restoreResult: const User(
            id: 'u1',
            email: 'tung@demo.local',
            displayName: 'Tung',
            username: 'tung',
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('HOME SCREEN'), findsOneWidget);
    });
  });
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo({
    this.restoreResult,
    this.restoreThrows = false,
    this.storedToken = false,
  });

  final User? restoreResult;
  final bool restoreThrows;
  final bool storedToken;

  @override
  Future<User?> restoreSession() async {
    if (restoreThrows) throw Exception('backend down');
    return restoreResult;
  }

  @override
  Future<bool> hasStoredToken() async => storedToken;

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<User> loginWithGoogle() => throw UnimplementedError();

  @override
  Future<User> loginWithApple() => throw UnimplementedError();

  @override
  Future<void> logout() async {}
}

class _Dummy extends StatelessWidget {
  const _Dummy(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Text(label)));
  }
}
