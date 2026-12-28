import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/offline/offline_provider.dart';
import 'package:travelplanner/core/router/shell_scaffold.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/app_update/application/app_update_provider.dart';
import 'package:travelplanner/features/app_update/data/app_update_models.dart';
import 'package:travelplanner/features/app_update/data/app_update_repository.dart';
import 'package:travelplanner/features/app_update/presentation/app_update_screen.dart';

/// Bố cục xoay ngang:
/// - Màn kiểm tra cập nhật: nội dung cuộn được tới nút "Kiểm tra
///   lại", nút không bị cắt sát đáy (đệm đáy 24 + safe area).
/// - Shell: khi ngang, nội dung chừa vùng đáy cho pill nav nên
///   pill không đè giữa nội dung (vd giữa ảnh Feed); khi dọc giữ
///   pill nổi trên nội dung như thiết kế.

class _FakeAppUpdateNotifier extends AppUpdateNotifier {
  @override
  AppUpdateState build() => const AppUpdateState(
    check: AppUpdateCheck(
      currentVersion: '1.0.0',
      minVersion: '1.0.0',
      status: UpdateStatus.upToDate,
      announcement:
          'Thông báo dài từ server để nội dung vượt chiều cao màn '
          'ngang và buộc phải cuộn xuống mới tới nút kiểm tra lại. '
          'Dòng thông báo tiếp theo cũng dài không kém để chắc chắn '
          'nút nằm ngoài vùng nhìn ban đầu khi xoay ngang.',
    ),
  );

  @override
  Future<void> check() async {}
}

class _FakeOfflineNotifier extends OfflineNotifier {
  @override
  OfflineState build() =>
      const OfflineState(isOnline: true, pendingCount: 0, isSyncing: false);
}

Widget _app(Widget home) => MaterialApp(
  theme: AppTheme.lightTheme,
  locale: const Locale('vi'),
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'kiểm tra cập nhật 800x360: cuộn hết tới nút Kiểm tra lại, '
    'nút không cắt sát đáy',
    (tester) async {
      _setSize(tester, const Size(800, 360));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appUpdateProvider.overrideWith(() => _FakeAppUpdateNotifier()),
          ],
          child: _app(const AppUpdateScreen()),
        ),
      );
      await tester.pump();

      final listView = find.byType(ListView);
      for (var i = 0; i < 6; i++) {
        await tester.drag(listView, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.pump();

      expect(tester.takeException(), isNull);
      final button = find.widgetWithText(FilledButton, 'Kiểm tra lại');
      expect(button, findsOneWidget);
      final rect = tester.getRect(button);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(
        rect.bottom,
        lessThanOrEqualTo(360 - 24 + 0.5),
        reason: 'Đáy nút phải cách đáy màn ít nhất đệm 24 khi ngang',
      );
    },
  );

  testWidgets(
    'shell 800x360: nội dung nằm trọn trên pill nav; '
    'shell 360x800: pill vẫn nổi trên nội dung',
    (tester) async {
      GoRouter buildRouter() => GoRouter(
        initialLocation: '/home',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                ShellScaffold(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/home',
                    builder: (_, _) => Container(
                      key: const ValueKey('branch_content'),
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
              for (final path in ['/map', '/chat', '/profile'])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: path,
                      builder: (_, _) => const SizedBox.expand(),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );

      Future<void> pumpShell(Size size) async {
        _setSize(tester, size);
        final router = buildRouter();
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              offlineProvider.overrideWith(() => _FakeOfflineNotifier()),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              locale: const Locale('vi'),
              supportedLocales: AppStrings.supportedLocales,
              localizationsDelegates:
                  GlobalMaterialLocalizations.delegates,
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
      }

      // Ngang: đáy nội dung ở trên mép trên pill (360 - 16 - 64 =
      // 280) với khoảng thở 8, pill không đè nội dung.
      await pumpShell(const Size(800, 360));
      expect(tester.takeException(), isNull);
      final landscapeRect = tester.getRect(
        find.byKey(const ValueKey('branch_content')),
      );
      expect(
        landscapeRect.bottom,
        lessThanOrEqualTo(360 - 16 - 64 - 8 + 0.5),
        reason: 'Nội dung ngang phải nằm trọn phía trên pill nav',
      );

      // Dọc: nội dung vẫn tràn toàn màn, pill nổi phía trên.
      await pumpShell(const Size(360, 800));
      expect(tester.takeException(), isNull);
      final portraitRect = tester.getRect(
        find.byKey(const ValueKey('branch_content')),
      );
      expect(portraitRect.bottom, closeTo(800, 0.5));
    },
  );
}
