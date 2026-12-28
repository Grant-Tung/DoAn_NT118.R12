import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/presentation/post_card.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/public_profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Test Profile blogger / Settings / Wallet.
/// Profile dùng font BeVietnamPro thật, kiểm tra 4 tab, thống kê,
/// giới thiệu bạn bè đã dời sang Settings, profile người khác, bấm tác
/// giả trên Feed và sweep tràn 3 viewport x sáng/tối.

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

Widget _wrap(
  Widget child,
  SharedPreferences prefs, {
  User user = _user,
  Brightness brightness = Brightness.light,
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(() => _FakeAuthNotifier(AuthState(user: user))),
    ],
    child: MaterialApp(
      theme: brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

/// Bọc GoRouter tối thiểu cho các thao tác bấm tác giả / mở profile khác.
Widget _wrapRouter(Widget child, SharedPreferences prefs) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: child),
      ),
      GoRoute(
        path: '/users/:id',
        builder: (_, state) =>
            PublicProfileScreen(userId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/passport',
        builder: (_, _) => const Scaffold(body: Text('Passport route')),
      ),
      GoRoute(
        path: '/chat',
        builder: (_, _) => const Scaffold(body: Text('Chat route')),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) =>
            Scaffold(body: Text('Chat ${state.pathParameters['id']}')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(const AuthState(user: _user)),
      ),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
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
  final nested = find.byType(NestedScrollView);
  final target = nested.evaluate().isNotEmpty
      ? nested.first
      : find.byType(Scrollable).first;
  if (find.byType(Scrollable).evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    try {
      await tester.drag(target, const Offset(0, -500));
    } catch (_) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(ChoiceChip, label);
  await tester.ensureVisible(chip);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(chip);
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

  testWidgets('Profile blogger: 4 tab + thong ke + khong gioi thieu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    // User giả phải khớp danh tính mock profile (u_demo_01 /
    // congtung.di): guard ở ProfileScreen loại profile không khớp
    // user đang đăng nhập, khi đó tên/@handle rơi về user giả và
    // không còn là Công Tùng/@congtung.di như kỳ vọng dưới.
    await tester.pumpWidget(
      _wrap(
        const ProfileScreen(),
        prefs,
        user: const User(
          id: 'u_demo_01',
          email: 'congtung@travelplanner.app',
          displayName: 'Công Tùng',
          username: 'congtung.di',
          role: 'user',
        ),
      ),
    );
    await _pumpSettled(tester);

    expect(find.text('Công Tùng'), findsOneWidget);
    expect(find.textContaining('@congtung.di'), findsOneWidget);
    expect(find.textContaining('14 tỉnh đã đi'), findsOneWidget);
    expect(find.text('Viết bài'), findsOneWidget);
    expect(find.text('Chỉnh sửa'), findsOneWidget);
    expect(find.text('Giới thiệu bạn bè'), findsNothing);
    expect(find.textContaining('TP-CONGTUNG'), findsNothing);
    // Ô Chuyến đi = 3: seed mặc định có 3 chuyến (Huế/Đà Nẵng-Hội An/Sa Pa).
    for (final value in ['24', '3', '14', '1,8N']) {
      expect(find.text(value), findsWidgets);
    }
    for (final tab in ['Bài viết', 'Chuyến đi', 'Đã lưu', 'Đánh giá']) {
      expect(find.widgetWithText(ChoiceChip, tab), findsOneWidget);
    }
    expect(find.text('2+'), findsWidgets);

    await _tapTab(tester, 'Chuyến đi');
    await _pumpSettled(tester);
    // Ô thống kê (3) khớp danh sách "Chuyến đi của bạn (3)".
    expect(find.text('Chuyến đi của bạn (3)'), findsOneWidget);
    expect(find.textContaining('Huế 3N2D'), findsWidgets);
    expect(find.textContaining('Tổng chi'), findsWidgets);

    await _tapTab(tester, 'Đã lưu');
    await _pumpSettled(tester);
    expect(find.text('Địa điểm'), findsWidgets);
    expect(find.text('Quán ăn'), findsOneWidget);
    await tester.tap(find.text('Quán ăn'));
    await tester.pump(const Duration(milliseconds: 300));
    await _pumpSettled(tester);
    expect(find.textContaining('Bún chả'), findsWidgets);

    await _tapTab(tester, 'Đánh giá');
    await _pumpSettled(tester);
    expect(find.textContaining('Chùa Thiên Mụ'), findsWidgets);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Profile sweep 3 viewport x sang/toi khong tran', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prefs = await _mockPrefs();

    for (final size in const [Size(320, 700), Size(360, 800), Size(412, 915)]) {
      for (final brightness in Brightness.values) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        final guard = _OverflowGuard()..start();
        await tester.pumpWidget(
          _wrap(const ProfileScreen(), prefs, brightness: brightness),
        );
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _pumpSettled(tester);
        guard.drain(tester);
        guard.stop();
        guard.check();
      }
    }
  });

  testWidgets('Profile nguoi khac: theo doi doi trang thai + nhan tin', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(
      _wrapRouter(const PublicProfileScreen(userId: 'matchaa'), prefs),
    );
    await _pumpSettled(tester);

    expect(find.text('Matchaa'), findsOneWidget);
    expect(find.textContaining('@matchaa'), findsOneWidget);
    expect(find.text('Theo dõi'), findsWidgets);
    await tester.tap(find.text('Theo dõi').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Đang theo dõi'), findsOneWidget);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Feed: bam ten tac gia mo profile nguoi khac', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    var postTaps = 0;
    const post = FeedPost(
      id: 'post_test_author',
      authorName: 'kimdidau',
      authorHandle: '@kimdidau',
      title: 'Huế cuối tuần',
      placeName: 'Chùa Thiên Mụ',
      address: 'Huế',
      category: 'Tham quan',
      createdAtLabel: '2 giờ trước',
      caption: 'Hoàng hôn rất đẹp.',
      rating: 4.8,
      reviewCount: 12,
      foodScore: 5,
      priceScore: 4,
      spaceScore: 5,
      serviceScore: 5,
      likeCount: 3,
      comments: [],
      accentColor: Color(0xFF10A3FE),
      images: ['assets/images/places/hue_temple.jpg'],
    );
    await tester.pumpWidget(
      _wrapRouter(
        SingleChildScrollView(
          child: PostCard(post: post, onTap: () => postTaps++),
        ),
        prefs,
      ),
    );
    await _pumpSettled(tester);
    await tester.tap(find.text('kimdidau'));
    await _pumpSettled(tester);

    expect(postTaps, 0);
    expect(find.text('Kim Đi Đâu'), findsOneWidget);
    expect(find.textContaining('@kimdidau'), findsOneWidget);
  });

  testWidgets('Settings user thuong: 4 nhom toi gian, khong quan tri', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final guard = _OverflowGuard()..start();
    await tester.pumpWidget(_wrap(const SettingsScreen(), prefs));
    await _pumpSettled(tester);

    for (final group in ['Tài khoản', 'Ứng dụng', 'Dữ liệu', 'Giới thiệu']) {
      expect(find.text(group), findsOneWidget);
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
    // Ví sao và giới thiệu bạn bè nhận thưởng đã ẩn khỏi Cài đặt.
    expect(find.text('Ví'), findsNothing);
    expect(find.text('Giới thiệu bạn bè'), findsNothing);
    expect(find.text('Nhập mã giới thiệu'), findsNothing);
    expect(find.textContaining('TP-CONGTUNG'), findsNothing);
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
    await tester.pumpWidget(_wrap(const SettingsScreen(), prefs, user: _admin));
    await _pumpSettled(tester);
    await _scrollThrough(tester);
    await _pumpSettled(tester);

    expect(find.text('Quản trị địa điểm'), findsOneWidget);

    guard.drain(tester);
    guard.stop();
    guard.check();
  });

  testWidgets('Wallet: render + Tong chi + quyet toan Splitwise', (
    tester,
  ) async {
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
    // Không còn thẻ Sao/AI Credits; chỉ còn thẻ Tổng chi.
    expect(find.text('AI Credits'), findsNothing);
    expect(find.text('Sao'), findsNothing);
    expect(find.text('Tổng chi'), findsWidgets);
    // Quyết toán Splitwise với số seed Huế: 11 khoản 822.342đ, trong đó
    // Kim nợ tung — mock loadUserNames map 'tung' -> 'Công Tùng' nên
    // hàng hiển thị là "Kim → Công Tùng". Mục quyết toán nằm dưới
    // biểu đồ + lịch sử giao dịch nên cuộn tới trước khi kiểm.
    await tester.scrollUntilVisible(find.text('Quyết toán nhóm'), 400);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Kim → Công Tùng'), findsWidgets);

    await _scrollThrough(tester);
    await _pumpSettled(tester);
    guard.drain(tester);
    guard.stop();
    guard.check();
  });
}
