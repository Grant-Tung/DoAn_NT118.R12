import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';
import 'package:travelplanner/features/feed/presentation/friends_tab.dart';

/// Tab "Bạn bè": chip lọc phải đổi nội dung thật (chuyến công khai của
/// bạn bè / bài check-in theo nhóm), không còn empty state Grunt mặc
/// định khi app đang có đầy bài của bạn bè.

Future<void> _pumpFriends(
  WidgetTester tester, {
  Size size = const Size(360, 800),
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: FriendsTab()),
      ),
      GoRoute(
        path: '/shared-trip/:id',
        builder: (_, state) =>
            Scaffold(body: Text('shared-trip:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/home/post/:id',
        builder: (_, state) =>
            Scaffold(body: Text('post:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/marketplace',
        builder: (_, _) => const Scaffold(body: Text('marketplace')),
      ),
      GoRoute(
        path: '/search',
        builder: (_, _) => const Scaffold(body: Text('search')),
      ),
      GoRoute(
        path: '/users/:slug',
        builder: (_, state) =>
            Scaffold(body: Text('user:${state.pathParameters['slug']}')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  // Feed mock tải ~120ms + skeleton tối thiểu 600ms; chuyến công khai
  // tải thêm ~160ms cho tổng chi động.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _verticalScrollable() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: _verticalScrollable(),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    // Font thật để đo tràn như trên máy (font Ahem mặc định của test
    // làm thẻ Top tích cực tràn giả vài px).
    final loader = FontLoader('BeVietnamPro')
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
    await loader.load();
  });

  testWidgets('mặc định thấy chuyến của bạn bè, không empty state', (
    tester,
  ) async {
    await _pumpFriends(tester);

    expect(find.text('Chuyến đi của bạn bè'), findsOneWidget);
    expect(find.text('Bạn bè chưa có bài nào'), findsNothing);

    await _scrollTo(tester, find.text('Huế 3N2D 2026'));
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);
    expect(find.textContaining('kimdidau'), findsWidgets);
    expect(find.text('Xem lịch trình'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bấm thẻ chuyến mở chi tiết chuyến công khai', (tester) async {
    await _pumpFriends(tester);

    await _scrollTo(tester, find.text('Xem lịch trình').first);
    await tester.tap(find.text('Xem lịch trình').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('shared-trip:trip_hue_2026'), findsOneWidget);
  });

  testWidgets('chip Nhà hàng và Lưu trú đổi nội dung thật', (tester) async {
    await _pumpFriends(tester);

    await tester.tap(find.text('Nhà hàng').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bạn bè check-in Nhà hàng'), findsOneWidget);
    expect(find.text('Chuyến đi của bạn bè'), findsNothing);
    await _scrollTo(tester, find.text('Quán Bò Tơ Ông Minh'));
    expect(find.text('Quán Bò Tơ Ông Minh'), findsWidgets);

    // Cuộn về đầu, rồi cuộn ngang hàng chip (chip Lưu trú nằm ngoài
    // mép phải màn 360px) để bấm được.
    await tester.drag(_verticalScrollable(), const Offset(0, 4000));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Lưu trú'),
      100,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      ).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Lưu trú').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bạn bè check-in Lưu trú'), findsOneWidget);
    await _scrollTo(tester, find.text(MockCatalog.hotels.first.title));
    expect(find.text(MockCatalog.hotels.first.title), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('không tràn ở 320x700 dark mode', (tester) async {
    await _pumpFriends(
      tester,
      size: const Size(320, 700),
      theme: AppTheme.darkTheme,
    );
    await _scrollTo(tester, find.text('Huế 3N2D 2026'));
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
