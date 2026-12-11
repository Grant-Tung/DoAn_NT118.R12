import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/onboarding/presentation/splash_screen.dart';
import 'package:travelplanner/shared/widgets/grunt_mascot.dart';
import 'package:travelplanner/shared/widgets/radar_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loader radar thay hamster ở splash (vòng sửa loader/feed/overflow):
/// `HamsterWheelLoader` đã bị xóa hẳn — file này assert splash hiện
/// `RadarLoader`, không còn tham chiếu nào tới hamster trong code/test.

void main() {
  group('RadarLoader', () {
    testWidgets('vẽ đủ vòng + vệt quét + 5 chấm sáng', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: RadarLoader(size: 150))),
        ),
      );
      expect(find.byType(RadarLoader), findsOneWidget);
      // Scope vào trong RadarLoader: Scaffold/MaterialApp cũng chứa
      // CustomPaint/RotationTransition riêng của chúng.
      expect(
        find.descendant(
          of: find.byType(RadarLoader),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(RadarLoader),
          matching: find.byType(RotationTransition),
        ),
        findsOneWidget,
      );
      for (final angle in [35, 115, 165, 250, 320]) {
        expect(find.byKey(ValueKey('radar-blip-$angle')), findsOneWidget);
      }
    });

    testWidgets('vệt quét xoay: turns đổi giá trị qua các frame',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: RadarLoader(size: 150))),
        ),
      );

      double turns() => tester
          .widget<RotationTransition>(
            find.descendant(
              of: find.byType(RadarLoader),
              matching: find.byType(RotationTransition),
            ),
          )
          .turns
          .value;

      final v1 = turns();
      await tester.pump(const Duration(milliseconds: 500));
      final v2 = turns();
      await tester.pump(const Duration(milliseconds: 500));
      final v3 = turns();
      expect(v2, isNot(v1));
      expect(v3, isNot(v2));
      // Chưa hết 1 chu kỳ 2s nên turns vẫn trong khoảng (0, 1).
      expect(v3, greaterThan(0));
      expect(v3, lessThan(1));
    });

    testWidgets('tôn trọng size truyền vào (splash dùng 120)', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: RadarLoader(size: 120))),
        ),
      );
      expect(tester.getSize(find.byType(RadarLoader)), const Size(120, 120));
      // Chấm sáng vẫn đủ 5, co theo tỉ lệ.
      for (final angle in [35, 115, 165, 250, 320]) {
        expect(find.byKey(ValueKey('radar-blip-$angle')), findsOneWidget);
      }
    });

    testWidgets('màu brand mặc định là AppColors.primary', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: RadarLoader())),
        ),
      );
      final loader = tester.widget<RadarLoader>(find.byType(RadarLoader));
      expect(loader.color, const Color(0xFF10A3FE));
      expect(loader.size, 150);
    });
  });

  group('SplashScreen với Grunt', () {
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
              builder: (context, state) => const SplashScreen(),
            ),
            GoRoute(
              path: '/auth',
              builder: (context, state) => const _Dummy('AUTH SCREEN'),
            ),
            GoRoute(
              path: '/home',
              builder: (context, state) => const _Dummy('HOME SCREEN'),
            ),
          ],
        );

    testWidgets('hiện Grunt + TravelPlanner trên splash',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider
                .overrideWithValue(_FakeAuthRepo(restoreResult: null)),
          ],
          child: MaterialApp.router(routerConfig: router()),
        ),
      );
      await tester.pump();
      expect(find.byType(GruntMascot), findsOneWidget);
      expect(find.text('TravelPlanner'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(RadarLoader), findsNothing);
      expect(
        find.text('Đồng hành cùng bạn khám phá thế giới'),
        findsOneWidget,
      );
      // Pump 2 frame khác nhau, không lỗi. Chỉ pump 100ms
      // mỗi lần (tổng 200ms < delay 900ms của _bootstrap) để splash
      // chưa điều hướng đi trước khi assert.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(GruntMascot), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(GruntMascot), findsOneWidget);
      // Cho bootstrap chạy hết (delay 900ms) để không còn Timer treo
      // khi test kết thúc.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    });
  });
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo({this.restoreResult});

  final User? restoreResult;

  @override
  Future<User?> restoreSession() async => restoreResult;

  @override
  Future<bool> hasStoredToken() async => false;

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
