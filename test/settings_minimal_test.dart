import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';

/// Cài đặt tối giản: đúng 4 nhóm Tài khoản / Ứng dụng / Dữ liệu /
/// Giới thiệu, không còn ví sao và giới thiệu bạn bè nhận thưởng,
/// Đăng xuất ở cuối và Xóa tài khoản nhỏ ít nổi bật.
class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    user: User(
      id: 'u_tung',
      email: 'congtung@travelplanner.app',
      displayName: 'Công Tùng',
      username: 'congtung.di',
      role: 'user',
    ),
  );
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Future<void> _pumpSettings(WidgetTester tester, {ThemeData? theme}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(() => _FakeAuthNotifier()),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        locale: const Locale('vi'),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SettingsScreen(),
      ),
    ),
  );
  await _pumpSettled(tester);
}

void main() {
  testWidgets('Cài đặt: 4 nhóm, không ví sao/giới thiệu nhận thưởng', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpSettings(tester);

    for (final group in ['Tài khoản', 'Ứng dụng', 'Dữ liệu', 'Giới thiệu']) {
      expect(find.text(group), findsOneWidget, reason: group);
    }
    for (final row in [
      'Hồ sơ cá nhân',
      'Thông tin đăng nhập',
      'Giao diện',
      'Ngôn ngữ',
      'Thông báo',
      'Đặt lại dữ liệu mẫu',
      'Phiên bản app',
      'Đăng xuất',
      'Xóa tài khoản',
    ]) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    // Đã ẩn khỏi bề mặt Cài đặt.
    expect(find.text('Ví'), findsNothing);
    expect(find.text('Giới thiệu bạn bè'), findsNothing);
    expect(find.text('Nhập mã giới thiệu'), findsNothing);
    expect(find.text('Gói PRO'), findsNothing);
    expect(find.textContaining('TP-CONGTUNG'), findsNothing);
    expect(tester.takeException(), isNull);

    // Thông tin đăng nhập bấm được thật, hiện email và tên đăng nhập.
    await tester.tap(find.text('Thông tin đăng nhập'));
    await _pumpSettled(tester);
    expect(find.textContaining('@congtung.di'), findsWidgets);
    expect(find.textContaining('congtung@travelplanner.app'), findsWidgets);
    await tester.tap(find.text('Đóng'));
    await _pumpSettled(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cài đặt tối 320x700 không tràn', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpSettings(tester, theme: AppTheme.darkTheme);

    final scrollable = find.byType(SingleChildScrollView);
    for (var i = 0; i < 4; i++) {
      await tester.drag(scrollable, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await _pumpSettled(tester);
    expect(find.text('Xóa tài khoản'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
