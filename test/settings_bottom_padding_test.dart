import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_colors.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';

/// Đệm đáy màn Cài đặt: cuộn hết phải thấy trọn nút "Đăng xuất" /
/// "Xóa tài khoản" nằm trên vùng thanh điều hướng nổi (nav pill)
/// với khoảng thở đủ bấm thoải mái, không bị pill đè/sát mép.
/// Chuẩn shell: đệm đáy 104 + safe area + 24 khoảng thở.
/// Mô tả "Đặt lại dữ liệu mẫu" dài phải xuống dòng hết, không cắt.
class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    user: User(
      id: 'u_tung',
      email: 'tung@demo.local',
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

void main() {
  for (final size in [const Size(360, 800), const Size(320, 700)]) {
    testWidgets(
      'Cài đặt ${size.width.toInt()}x${size.height.toInt()}: '
      'nút Xóa tài khoản cuộn lên trên nav pill',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authProvider.overrideWith(() => _FakeAuthNotifier()),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('vi'),
              supportedLocales: AppStrings.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const SettingsScreen(),
            ),
          ),
        );
        await _pumpSettled(tester);

        // Cuộn xuống cuối danh sách.
        final scrollable = find.byType(SingleChildScrollView);
        for (var i = 0; i < 8; i++) {
          await tester.drag(scrollable, const Offset(0, -600));
          await tester.pump(const Duration(milliseconds: 200));
        }
        await _pumpSettled(tester);

        expect(tester.takeException(), isNull);
        final deleteButton = find.text('Xóa tài khoản');
        expect(deleteButton, findsOneWidget);
        expect(find.text('Đăng xuất'), findsOneWidget);

        // Đáy nút phải nằm trên vùng nav pill với khoảng thở 24
        // (đệm đáy 104 + 24, safe area trong test bằng 0 nên đáy
        // nút <= height - 128; mép trên pill ở height - 80).
        final rect = tester.getRect(deleteButton);
        expect(
          rect.bottom,
          lessThanOrEqualTo(
            size.height - AppColors.shellBottomPadding - 24 + 0.5,
          ),
          reason:
              'Đáy nút Xóa tài khoản (${rect.bottom}) phải nằm trên '
              'vùng nav pill với khoảng thở 24 '
              '(<= ${size.height - AppColors.shellBottomPadding - 24})',
        );
        expect(rect.top, greaterThanOrEqualTo(0));
        // Nút Đăng xuất cũng trọn trên pill.
        expect(
          tester.getRect(find.text('Đăng xuất')).bottom,
          lessThanOrEqualTo(size.height - 80),
        );

        // Mô tả đặt lại dữ liệu xuống dòng hết (không ellipsis 1
        // dòng): chiều cao chữ lớn hơn một dòng 12.5px.
        final resetSub = find.textContaining('Xóa chuyến đi');
        expect(resetSub, findsOneWidget);
        expect(
          tester.getRect(resetSub).height,
          greaterThan(20),
          reason: 'Mô tả đặt lại dữ liệu phải xuống dòng, không bị cắt',
        );
      },
    );
  }
}
