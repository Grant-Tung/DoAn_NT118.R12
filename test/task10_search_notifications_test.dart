import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';
import 'package:travelplanner/features/notifications/data/notification_models.dart';
import 'package:travelplanner/features/notifications/data/notifications_repository.dart';
import 'package:travelplanner/features/notifications/presentation/notification_bell_button.dart';
import 'package:travelplanner/features/notifications/presentation/notifications_screen.dart';
import 'package:travelplanner/features/search/application/search_provider.dart';
import 'package:travelplanner/features/search/data/search_models.dart';
import 'package:travelplanner/features/search/data/search_repository.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';

/// Task 10 phần B: tìm kiếm tổng (MockCatalog + chuyến/bài local,
/// khớp không dấu, lịch sử local) và thông báo (8 mục mẫu, điều hướng
/// đúng đích, đã đọc lưu local, badge giảm).

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

Future<void> _loadFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

void _viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Widget _app(SharedPreferences prefs, GoRouter router) {
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  );
}

GoRoute _placeholder(String path, String label) => GoRoute(
  path: path,
  builder: (context, state) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.pop(),
      ),
    ),
    body: Center(child: Text('$label:${state.pathParameters['id']}')),
  ),
);

void main() {
  setUpAll(_loadFonts);

  group('Tìm kiếm tổng trên MockCatalog + dữ liệu local', () {
    test('foldVietnamese bỏ dấu đúng', () {
      expect(foldVietnamese('Đà Lạt'), 'da lat');
      expect(foldVietnamese('Huế'), 'hue');
      expect(foldVietnamese('  Lẩu Gà Lá É '), 'lau ga la e');
    });

    test('"Đà Lạt" và "da lat" cho cùng kết quả, đủ nhóm', () async {
      await _prefs();
      final repo = MockSearchRepository();
      final accented = await repo.searchAll('Đà Lạt');
      final plain = await repo.searchAll('da lat');

      expect(plain.places.map((p) => p.id), accented.places.map((p) => p.id));
      expect(
        plain.places.map((p) => p.id),
        containsAll(MockCatalog.placesByCity('Đà Lạt').map((p) => p.id)),
      );
      expect(plain.places.first.route, startsWith('/place/'));
      expect(
        plain.foods.map((f) => f.id),
        containsAll(MockCatalog.foodsByCity('Đà Lạt').map((f) => f.id)),
      );
      expect(plain.foods.first.route, startsWith('/food/'));
      // Chuyến công khai mẫu Đà Lạt mở màn chuyến chia sẻ.
      final dalatTrip = plain.trips.firstWhere(
        (t) => t.id == 'trip_dalat_2026',
      );
      expect(dalatTrip.route, '/shared-trip/trip_dalat_2026');
      // Người dùng ở Đà Lạt cũng ra theo thành phố.
      expect(
        plain.users.map((u) => u.username),
        containsAll(['matchaa', 'nhungoc']),
      );
      expect(
        plain.users.firstWhere((u) => u.username == 'nhungoc').route,
        '/users/nhungocnguyen',
      );
    });

    test('chuyến và bài người dùng tạo local tìm được không dấu', () async {
      await _prefs({
        LocalDemoStore.tripsKey: jsonEncode([
          {
            'id': 'usr_1001',
            'title': 'Đà Lạt riêng của tôi',
            'destinations': ['Đà Lạt'],
            'dateRangeLabel': '01.01 → 03.01.2027',
            'coverImage': '',
          },
        ]),
        LocalDemoStore.postsKey: jsonEncode([
          {
            'id': 'usr_2002',
            'title': 'Săn mây Cầu Đất buổi sớm',
            'caption': 'Mây dày đặc luôn',
            'placeName': 'Cầu Đất, Đà Lạt',
            'authorName': 'Công Tùng',
            'images': <String>[],
          },
        ]),
      });
      final repo = MockSearchRepository();

      final trips = await repo.searchAll('da lat rieng');
      expect(trips.trips.map((t) => t.id), contains('usr_1001'));
      expect(
        trips.trips.firstWhere((t) => t.id == 'usr_1001').route,
        '/trips/usr_1001',
      );

      final posts = await repo.searchAll('san may');
      expect(posts.posts.map((p) => p.id), contains('usr_2002'));
      expect(posts.posts.first.route, '/home/post/usr_2002');
    });

    test('lịch sử lưu tp_v1_search_history, đọc lại + xóa từng mục', () async {
      final prefs = await _prefs();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(searchProvider.notifier).submitQuery('Đà Lạt');
      await container.read(searchProvider.notifier).submitQuery('Huế');
      expect(prefs.getStringList('tp_v1_search_history'), ['Huế', 'Đà Lạt']);

      // Container mới (mở lại app) đọc lại lịch sử.
      final reopened = ProviderContainer();
      addTearDown(reopened.dispose);
      reopened.read(searchProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(reopened.read(searchProvider).history, ['Huế', 'Đà Lạt']);

      await reopened.read(searchProvider.notifier).removeHistoryItem('Huế');
      expect(prefs.getStringList('tp_v1_search_history'), ['Đà Lạt']);
      await reopened.read(searchProvider.notifier).clearHistory();
      expect(prefs.getStringList('tp_v1_search_history'), isNull);
    });
  });

  group('Thông báo mẫu + đã đọc lưu local', () {
    test('8 thông báo, 5 chưa đọc, đọc xong mở lại vẫn đã đọc', () async {
      final prefs = await _prefs();
      final repo = MockNotificationsRepository();
      final items = await repo.getNotifications();
      expect(items, hasLength(8));
      expect(items.where((n) => !n.isRead), hasLength(5));
      expect(await repo.getUnreadCount(), 5);
      // Mọi thông báo đều có avatar/ảnh + đích điều hướng thật.
      for (final n in items) {
        expect(n.avatarUrl, isNotNull, reason: n.id);
        expect(n.targetRoute, isNotNull, reason: n.id);
        expect(n.relativeTimeLabel(), isNotEmpty, reason: n.id);
      }

      await repo.markRead('n_mock_1');
      expect(prefs.getString(LocalDemoStore.notificationsReadKey), isNotNull);

      // Instance mới (mở lại app): trạng thái đã đọc còn nguyên.
      final reopened = MockNotificationsRepository();
      expect(await reopened.getUnreadCount(), 4);
      final after = await reopened.getNotifications();
      expect(after.firstWhere((n) => n.id == 'n_mock_1').isRead, isTrue);

      await reopened.markAllRead();
      expect(await MockNotificationsRepository().getUnreadCount(), 0);
    });

    test('nhãn thời gian tương đối', () {
      final now = DateTime(2026, 12, 12, 12);
      String label(Duration ago) => AppNotification(
        id: 'x',
        type: 'all',
        title: 't',
        createdAt: now.subtract(ago).toIso8601String(),
      ).relativeTimeLabel(now);
      expect(label(const Duration(minutes: 25)), '25 phút trước');
      expect(label(const Duration(hours: 2)), '2 giờ trước');
      expect(label(const Duration(days: 1)), 'Hôm qua');
      expect(label(const Duration(days: 3)), '3 ngày trước');
    });
  });

  testWidgets('Search UI: gõ "da lat" ra nhóm, chạm địa điểm mở chi tiết', (
    tester,
  ) async {
    _viewport(tester, const Size(360, 800));
    final prefs = await _prefs();
    final router = GoRouter(
      initialLocation: '/search',
      routes: [
        GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
        _placeholder('/place/:id', 'PLACE'),
        _placeholder('/food/:id', 'FOOD'),
        _placeholder('/trips/:id', 'TRIP'),
        _placeholder('/shared-trip/:id', 'SHARED'),
        _placeholder('/users/:id', 'USER'),
      ],
    );
    await tester.pumpWidget(_app(prefs, router));
    await _settle(tester);

    // Ô trống: có gợi ý tìm kiếm + gợi ý theo dõi.
    expect(find.text('Gợi ý tìm kiếm'), findsOneWidget);
    expect(find.text('Gợi ý theo dõi'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'da lat');
    await _settle(tester);
    expect(find.text('Địa điểm'), findsWidgets);
    expect(find.text('Món ăn'), findsWidgets);
    expect(find.text('Chuyến đi'), findsWidgets);

    final firstPlace = MockCatalog.placesByCity('Đà Lạt').first;
    await tester.tap(find.text(firstPlace.name).first);
    await _settle(tester, 3);
    expect(find.text('PLACE:${firstPlace.id}'), findsOneWidget);
    // Chạm kết quả cũng ghi lịch sử.
    expect(prefs.getStringList('tp_v1_search_history'), contains('da lat'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Search UI: lịch sử hiện khi ô trống, xóa được từng mục', (
    tester,
  ) async {
    _viewport(tester, const Size(320, 700));
    final prefs = await _prefs({
      'tp_v1_search_history': ['Huế', 'Đà Lạt'],
    });
    final router = GoRouter(
      initialLocation: '/search',
      routes: [
        GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
      ],
    );
    await tester.pumpWidget(_app(prefs, router));
    await _settle(tester);
    expect(find.text('Đã tìm gần đây'), findsOneWidget);
    expect(find.text('Huế'), findsWidgets);

    await tester.tap(find.byIcon(Icons.close).first);
    await _settle(tester, 2);
    expect(prefs.getStringList('tp_v1_search_history'), ['Đà Lạt']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Notifications UI: badge 5, chạm thông báo mở chuyến + badge giảm',
    (tester) async {
      _viewport(tester, const Size(360, 800));
      final prefs = await _prefs();
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: NotificationBellButton())),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const NotificationsScreen(),
          ),
          _placeholder('/trips/:id', 'TRIP'),
          _placeholder('/shared-trip/:id', 'SHARED'),
          _placeholder('/home/post/:id', 'POST'),
          _placeholder('/users/:id', 'USER'),
          GoRoute(
            path: '/bookings',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('BOOKINGS'))),
          ),
        ],
      );
      await tester.pumpWidget(_app(prefs, router));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('notification-unread-badge')),
        findsOneWidget,
      );
      expect(find.text('5'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await _settle(tester);
      expect(find.text('Kim mời bạn vào chuyến "Huế 3N2D"'), findsOneWidget);
      expect(find.text('25 phút trước'), findsOneWidget);
      expect(find.text('Đánh dấu tất cả đã đọc'), findsOneWidget);

      await tester.tap(find.text('Kim mời bạn vào chuyến "Huế 3N2D"'));
      await _settle(tester, 3);
      expect(find.text('TRIP:trip_hue_2026'), findsOneWidget);
      expect(
        prefs.getString(LocalDemoStore.notificationsReadKey),
        contains('n_mock_1'),
      );

      // Quay về trang chủ: badge giảm còn 4.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await _settle(tester, 3);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await _settle(tester, 3);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('5'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Không tràn ở 320x700 và 360x800 (search + notifications)', (
    tester,
  ) async {
    for (final size in [const Size(320, 700), const Size(360, 800)]) {
      _viewport(tester, size);
      final prefs = await _prefs();
      final router = GoRouter(
        initialLocation: '/search',
        routes: [
          GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const NotificationsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(_app(prefs, router));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Đà Lạt');
      await _settle(tester);
      // Cuộn hết danh sách kết quả.
      for (var i = 0; i < 5; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull, reason: 'search $size');

      router.go('/notifications');
      await _settle(tester);
      for (var i = 0; i < 5; i++) {
        await tester.drag(
          find.byType(ListView).last,
          const Offset(0, -600),
          warnIfMissed: false,
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull, reason: 'notifications $size');
    }
  });
}
