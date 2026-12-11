import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/chat/presentation/chat_inbox_screen.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_screen.dart';
import 'package:travelplanner/features/notifications/presentation/notifications_screen.dart';
import 'package:travelplanner/features/passport/presentation/passport_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Đợt 4 — E2: test cho Search / Notifications / Chat / Marketplace /
/// Passport. ChatInboxScreen trước vòng này CHƯA CÓ test nào (0 lần
/// xuất hiện trong test/); Notifications và Passport chỉ có mặt trong
/// sweep/widget_test. Mỗi test: màn render được + không overflow ở
/// 360x800 (font BeVietnamPro thật) + 1-2 hành vi chính (lọc tab/chip).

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

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(const AuthState(user: _user)),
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

Future<void> _setViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

  testWidgets('Search: 6 chip + go tu khoa + loc chip Mon an',
      (tester) async {
    await _setViewport(tester);
    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const SearchScreen(), prefs));
    await _pumpSettled(tester);

    // Gõ từ khóa trước: 6 chip lọc chỉ hiện khi đã có truy vấn.
    await tester.enterText(find.byType(TextField).first, 'Huế');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    for (final chip in [
      'Tất cả',
      'Địa điểm',
      'Bài đăng',
      'Người dùng',
      'Món ăn',
      'Chuyến đi',
    ]) {
      expect(find.text(chip), findsWidgets);
    }
    // Kết quả tìm kiếm có nội dung khớp từ khóa (mock trả địa điểm Huế).
    expect(find.textContaining('Huế'), findsWidgets);

    await _tapText(tester, 'Món ăn');
    await _pumpSettled(tester);
    await _scrollThrough(tester);
    await _pumpSettled(tester);

    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Notifications: 3 tab + loi moi / yeu cau', (tester) async {
    await _setViewport(tester);
    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const NotificationsScreen(), prefs));
    await _pumpSettled(tester);

    expect(find.text('Đừng bỏ lỡ cuộc vui nào! 🎉'), findsOneWidget);
    expect(find.text('Bật ngay'), findsOneWidget);
    for (final tab in ['Tất cả', 'Lời mời', 'Yêu cầu']) {
      expect(find.text(tab), findsWidgets);
    }

    // Tab Lời mời: thẻ lời mời từ /trips/invitations/pending (mock:
    // Kim mời vào chuyến Huế — tiêu đề thẻ là tên chuyến).
    await _tapText(tester, 'Lời mời');
    await _pumpSettled(tester);
    expect(find.text('Huế 3N2D'), findsWidgets);
    expect(find.text('Bạn được mời tham gia chuyến đi này'), findsWidgets);

    // Tab Yêu cầu: yêu cầu xin vào chuyến (mock: Linh, Hà Nội cuối tuần).
    await _tapText(tester, 'Yêu cầu');
    await _pumpSettled(tester);
    expect(find.text('Hà Nội cuối tuần'), findsWidgets);
    expect(find.text('Cho mình tham gia với nhé!'), findsWidgets);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('ChatInbox: render + loc tab Chua doc / Nhom / Dat cho',
      (tester) async {
    await _setViewport(tester);
    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const ChatInboxScreen(), prefs));
    await _pumpSettled(tester);

    expect(find.text('Trò chuyện'), findsOneWidget);
    for (final tab in ['Tất cả', 'Chưa đọc', 'Nhóm', 'Tin nhắn']) {
      expect(find.text(tab), findsWidgets);
    }
    // Chip "Đặt chỗ" nằm ngoài màn hình 360px (dải tab cuộn ngang,
    // ListView.builder chỉ build chip đã hiện) — cuộn tới rồi mới assert.
    await tester.scrollUntilVisible(
      find.text('Đặt chỗ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Đặt chỗ'), findsWidgets);
    // Mock chat: Grunt (AI) + nhóm Huế + đặt chỗ Meliá + bạn Matchaa.
    expect(find.text('Grunt'), findsOneWidget);
    expect(find.text('Nhóm Huế 3N2D 2026'), findsOneWidget);
    expect(find.text('Meliá Vinpearl Hue'), findsOneWidget);
    expect(find.text('Matchaa'), findsOneWidget);
    // Badge chưa đọc: nhóm Huế có 2 tin chưa đọc.
    expect(find.text('2'), findsWidgets);

    // Tab Nhóm: chỉ còn hội thoại nhóm, Grunt biến mất.
    await _tapText(tester, 'Nhóm');
    await _pumpSettled(tester);
    expect(find.text('Nhóm Huế 3N2D 2026'), findsOneWidget);
    expect(find.text('Grunt'), findsNothing);

    // Tab Chưa đọc: chỉ hội thoại có unread > 0 (nhóm Huế + Matchaa).
    await _tapText(tester, 'Chưa đọc');
    await _pumpSettled(tester);
    expect(find.text('Meliá Vinpearl Hue'), findsNothing);
    expect(find.text('Matchaa'), findsOneWidget);

    // Tab Đặt chỗ: chỉ còn Meliá (cuộn chip vào khung hình trước khi bấm).
    await tester.scrollUntilVisible(
      find.text('Đặt chỗ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _tapText(tester, 'Đặt chỗ');
    await _pumpSettled(tester);
    expect(find.text('Meliá Vinpearl Hue'), findsOneWidget);
    expect(find.text('Matchaa'), findsNothing);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Marketplace: render + loc Khach san / Hoat dong',
      (tester) async {
    await _setViewport(tester);
    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const MarketplaceScreen(), prefs));
    await _pumpSettled(tester);

    expect(find.text('Marketplace'), findsOneWidget);
    for (final chip in ['Tất cả', 'Khách sạn', 'Hoạt động']) {
      expect(find.text(chip), findsWidgets);
    }
    expect(
      find.text('Meliá Vinpearl Hue — Phòng Deluxe'),
      findsWidgets,
    );
    expect(find.text('Du thuyền Sông Hương & Ca Huế tối'), findsWidgets);

    // Lọc Khách sạn: tour/du thuyền biến mất.
    await _tapText(tester, 'Khách sạn');
    await _pumpSettled(tester);
    expect(
      find.text('Meliá Vinpearl Hue — Phòng Deluxe'),
      findsWidgets,
    );
    expect(find.text('Du thuyền Sông Hương & Ca Huế tối'), findsNothing);

    // Lọc Hoạt động: khách sạn biến mất.
    await _tapText(tester, 'Hoạt động');
    await _pumpSettled(tester);
    expect(find.text('Du thuyền Sông Hương & Ca Huế tối'), findsWidgets);
    expect(
      find.text('Meliá Vinpearl Hue — Phòng Deluxe'),
      findsNothing,
    );

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Passport: 3 tab Tong quan / Ban do / Timeline',
      (tester) async {
    await _setViewport(tester);
    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const PassportScreen(), prefs));
    await _pumpSettled(tester);

    expect(find.text('Hộ chiếu du lịch'), findsOneWidget);
    for (final tab in ['Tổng quan', 'Bản đồ', 'Timeline']) {
      expect(find.text(tab), findsWidgets);
    }

    await _tapText(tester, 'Timeline');
    await _pumpSettled(tester);
    await _tapText(tester, 'Bản đồ');
    await _pumpSettled(tester);
    await _tapText(tester, 'Tổng quan');
    await _scrollThrough(tester);
    await _pumpSettled(tester);

    guard.drain(tester);
    guard.stop();
    guard.check();
  });
}
