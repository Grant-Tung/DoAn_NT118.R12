import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/core/localization/app_strings.dart';
import 'package:goroute_fe/core/storage/prefs_service.dart';
import 'package:goroute_fe/core/theme/app_theme.dart';
import 'package:goroute_fe/features/auth/application/auth_provider.dart';
import 'package:goroute_fe/features/auth/data/user_model.dart';
import 'package:goroute_fe/features/budget/presentation/wallet_screen.dart';
import 'package:goroute_fe/features/profile/presentation/profile_screen.dart';
import 'package:goroute_fe/features/profile/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Đợt 4 — E2: test cho Profile / Settings / Wallet.
/// Trước vòng này 3 màn này chỉ xuất hiện trong overflow sweep (render
/// + cuộn) và vài assert rời rạc trong widget_test — chưa có file test
/// hành vi riêng. Mỗi test: màn render được + không overflow ở 360x800
/// (font BeVietnamPro thật, như overflow_sweep_test.dart) + 1-2 hành vi
/// chính (đổi tab Profile, phân quyền admin ở Settings, số liệu Ví).

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

const _user = User(
  id: 'u_tung',
  email: 'tung@demo.local',
  displayName: 'Tung',
  username: 'tung',
  role: 'user',
);

const _admin = User(
  id: 'u_admin',
  email: 'admin_demo@admin.local',
  displayName: 'Admin Demo',
  username: 'admin_demo',
  role: 'admin',
);

Widget _wrap(Widget child, SharedPreferences prefs, {User user = _user}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(AuthState(user: user)),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

final _overflowRe = RegExp(
  r'A RenderFlex overflowed by (\d+(?:\.\d+)?) pixels on the (right|bottom)',
);

List<String> _overflowLines(String text) {
  final flat = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _overflowRe
      .allMatches(flat)
      .map((m) => 'overflow ${m.group(1)}px ${m.group(2)}')
      .toList();
}

/// Thu lỗi overflow trong lúc pump + cuộn, fail ở cuối test nếu còn tràn.
class _OverflowGuard {
  final List<String> found = [];
  FlutterExceptionHandler? _old;

  void start() {
    _old = FlutterError.onError;
    FlutterError.onError = (details) {
      final lines = _overflowLines(
        '${details.exceptionAsString()}\n${details.toString()}',
      );
      if (lines.isNotEmpty) {
        found.addAll(lines);
      } else {
        _old?.call(details);
      }
    };
  }

  void stop() => FlutterError.onError = _old;

  void drain(WidgetTester tester) {
    for (var i = 0; i < 10; i++) {
      final Object? e = tester.takeException();
      if (e == null) break;
      found.addAll(_overflowLines(e.toString()));
    }
  }

  void check() => expect(found, isEmpty, reason: 'Tràn RenderFlex: $found');
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Future<void> _scrollThrough(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    try {
      await tester.drag(scrollables.first, const Offset(0, -500));
    } catch (_) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  if (f.evaluate().isEmpty) return;
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f.first, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _loadAppFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

void main() {
  setUpAll(_loadAppFonts);

  testWidgets('Profile: render + 5 tab + khong overflow 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const ProfileScreen(), prefs));
    await _pumpSettled(tester);

    // Hình 14.16: tên + handle + nút "Viết bài" (chỗ đăng bài).
    expect(find.text('Viết bài'), findsOneWidget);
    expect(find.textContaining('@'), findsWidgets);
    for (final tab in ['Bài đăng', 'Chuyến đi', 'Check-in', 'Đã lưu']) {
      expect(find.text(tab), findsWidgets);
    }

    // Tab "Chuyến đi": danh sách trip của mình, có chuyến mẫu Huế.
    // (Dùng widgetWithText vì "Chuyến đi" còn xuất hiện ở ô thống kê.)
    await tester.tap(find.widgetWithText(ChoiceChip, 'Chuyến đi'));
    await tester.pump(const Duration(milliseconds: 300));
    await _pumpSettled(tester);
    expect(find.textContaining('Huế 3N2D'), findsWidgets);

    // Đổi qua các tab còn lại: chỉ đổi state nội bộ, không crash.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Check-in'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Đã lưu'));
    await tester.pump(const Duration(milliseconds: 300));
    await _scrollThrough(tester);
    await _pumpSettled(tester);

    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Settings user thuong: du hang + khong thay muc Quan tri',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const SettingsScreen(), prefs));
    await _pumpSettled(tester);

    for (final row in ['Ví', 'Thông báo', 'Ngôn ngữ', 'Gói PRO']) {
      expect(find.text(row), findsWidgets);
    }
    // Mục quản trị chỉ dành cho admin — user thường không thấy.
    expect(find.text('Quản trị địa điểm'), findsNothing);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Settings admin: thay muc Quan tri dia diem', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(
      _wrap(const SettingsScreen(), prefs, user: _admin),
    );
    await _pumpSettled(tester);
    await _scrollThrough(tester);
    await _pumpSettled(tester);

    expect(find.text('Quản trị địa điểm'), findsOneWidget);

    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Wallet: render + AI Credits + quyet toan Splitwise',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const WalletScreen(), prefs));
    await _pumpSettled(tester);
    // Mock settlement có delay 150ms — chờ thêm cho danh sách nợ hiện.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ví & Quyết toán'), findsOneWidget);
    // Ô 500 hiển thị đúng icon ✨ + số, không gắn nhãn "AI Credits" sai
    // chỗ — nhưng tiêu đề cột vẫn là "AI Credits" theo API /me/ai-credits.
    expect(find.text('AI Credits'), findsWidgets);
    expect(find.text('Tổng chi'), findsWidgets);
    // Quyết toán Splitwise với số seed Huế: 11 khoản 822.342đ, trong đó
    // Kim nợ tung — mock loadUserNames map 'tung' -> 'Công Tùng' nên
    // hàng hiển thị là "Kim → Công Tùng".
    expect(find.textContaining('Kim → Công Tùng'), findsWidgets);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });
}
