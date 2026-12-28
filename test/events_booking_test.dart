import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/events/data/events_models.dart';
import 'package:travelplanner/features/events/data/events_repository.dart';
import 'package:travelplanner/features/events/presentation/events_screen.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';

/// lọc thành phố/loại sự kiện, tab Gặp gỡ lọc
/// thành phố + đăng ký, đặt vé từ thẻ/chi tiết ra mã TP-EVT + QR,
/// không tràn ở 320x700.
///
/// Mock repository delay 150ms mỗi lần gọi nên dùng pumpAndSettle;
/// toast tự tắt sau 2s nên cuối test có pump 3s để xả timer.

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    user: User(
      id: 'u_demo',
      email: 'demo@travelplanner.local',
      displayName: 'Công Tùng',
      username: 'congtung.di',
      role: 'user',
    ),
  );
}

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(_FakeAuthNotifier.new),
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

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

final _overflowRe = RegExp(
  r'A RenderFlex overflowed by (\d+) pixels on the (right|bottom)',
);

/// Thu lỗi tràn RenderFlex trong lúc pump/cuộn; fail ở cuối test.
class _OverflowGuard {
  final List<String> found = [];
  FlutterExceptionHandler? _oldOnError;

  void start() {
    _oldOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final flat = '${details.exceptionAsString()}\n${details.toString()}'
          .replaceAll('\n', ' ')
          .replaceAll(RegExp(r'\s+'), ' ');
      final lines = _overflowRe
          .allMatches(flat)
          .map(
            (m) =>
                'A RenderFlex overflowed by ${m.group(1)} pixels '
                'on the ${m.group(2)}.',
          )
          .toList();
      if (lines.isNotEmpty) {
        found.addAll(lines);
      } else {
        _oldOnError?.call(details);
      }
    };
  }

  void stop(WidgetTester tester, String label) {
    FlutterError.onError = _oldOnError;
    for (var i = 0; i < 10; i++) {
      final e = tester.takeException();
      if (e == null) break;
      final flat = e.toString().replaceAll('\n', ' ');
      found.addAll(
        _overflowRe
            .allMatches(flat)
            .map(
              (m) =>
                  'A RenderFlex overflowed by ${m.group(1)} pixels '
                  'on the ${m.group(2)}.',
            ),
      );
    }
    expect(
      found,
      isEmpty,
      reason: 'Tràn RenderFlex ở $label:\n${found.join('\n')}',
    );
  }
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

void main() {
  setUpAll(_loadAppFonts);

  group('Events — dữ liệu mẫu', () {
    test('MockCatalog.events đủ category/giá/ảnh, mỗi category có sự kiện', () {
      final events = MockCatalog.events;
      expect(events, hasLength(8));
      for (final e in events) {
        expect(e.category, isNotEmpty, reason: '${e.id} thiếu category');
        expect(e.ticketPriceVnd, greaterThan(0), reason: '${e.id} giá vé');
        expect(e.image, isNotEmpty, reason: '${e.id} thiếu ảnh');
      }
      final categories = events.map((e) => e.category).toSet();
      expect(
        categories,
        containsAll([
          'Tham quan',
          'Âm nhạc',
          'Thể thao',
          'Ẩm thực',
          'Trải nghiệm',
        ]),
      );
      expect(events.where((e) => e.city == 'Hà Nội'), hasLength(3));
      expect(events.where((e) => e.city == 'Huế'), hasLength(2));
      expect(events.where((e) => e.city == 'Đà Lạt'), hasLength(3));
    });

    test('EventItem/MeetupItem parse field mới + mặc định an toàn', () {
      final full = EventItem.fromJson({
        'id': 'e1',
        'title': 'Ca Huế',
        'startTime': '2026-12-20T19:00:00',
        'endTime': '2026-12-20T21:00:00',
        'category': 'Âm nhạc',
        'price_minor': 250000,
        'images': ['assets/images/places/halong.jpg'],
      });
      expect(full.category, 'Âm nhạc');
      expect(full.ticketPriceVnd, 250000);
      expect(full.image, 'assets/images/places/halong.jpg');

      final bare = EventItem.fromJson({'id': 'e2', 'title': 'Trống'});
      expect(bare.category, 'Sự kiện');
      expect(bare.ticketPriceVnd, 0);
      expect(bare.image, '');

      final meetup = MeetupItem.fromJson({
        'id': 'm1',
        'title': 'Cà phê',
        'city': 'Huế',
        'lat': 16.46,
        'lng': 107.59,
        'time': '2026-12-20T08:00:00',
      });
      expect(meetup.city, 'Huế');
    });

    test('meetup seed đủ Hà Nội/Huế/Đà Lạt, thời gian tương lai', () async {
      final meetups = await MockEventsRepository().listMeetups();
      for (final city in ['Hà Nội', 'Huế', 'Đà Lạt']) {
        expect(
          meetups.where((m) => m.city == city),
          isNotEmpty,
          reason: 'Thiếu meetup ở $city',
        );
      }
      for (final m in meetups) {
        expect(m.time.isAfter(DateTime.now()), isTrue, reason: m.id);
      }
    });
  });

  group('Events — UI', () {
    testWidgets('lọc thành phố Huế chỉ còn sự kiện Huế, không chip Đà Nẵng', (
      tester,
    ) async {
      _setSize(tester, const Size(360, 800));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();

      // Chip thành phố chỉ 3 nơi có dữ liệu.
      expect(find.text('Đà Nẵng'), findsNothing);

      await tester.tap(find.text('Huế').first);
      await tester.pumpAndSettle();

      expect(find.text('Nghe ca Huế trên sông Hương'), findsOneWidget);
      expect(find.text('Tham quan Đại Nội lúc bình minh'), findsOneWidget);
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsNothing);
      expect(find.text('Chợ đêm Đà Lạt — săn đồ len'), findsNothing);
      // Giá vé hiện trên thẻ.
      expect(find.text('250.000đ/vé'), findsOneWidget);
      expect(find.text('200.000đ/vé'), findsOneWidget);
    });

    testWidgets('lọc category hoạt động + lọc rỗng có nút xóa bộ lọc', (
      tester,
    ) async {
      _setSize(tester, const Size(360, 800));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();

      // Chip loại đứng trước thẻ trong cây widget nên.first là chip.
      await tester.tap(find.text('Âm nhạc').first);
      await tester.pumpAndSettle();
      expect(find.text('Nghe ca Huế trên sông Hương'), findsOneWidget);
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsNothing);

      // Đổi sang Thể thao rồi lọc Huế (Huế không có Thể thao) -> rỗng.
      await tester.tap(find.text('Thể thao').first);
      await tester.pumpAndSettle();
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsOneWidget);
      await tester.tap(find.text('Huế').first);
      await tester.pumpAndSettle();
      expect(find.text('Không có sự kiện phù hợp'), findsOneWidget);

      await tester.tap(find.text('Xóa bộ lọc'));
      await tester.pumpAndSettle();
      expect(find.text('Không có sự kiện phù hợp'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsOneWidget);
    });

    testWidgets('tab Gặp gỡ lọc Đà Lạt có meetup + đăng ký tham gia', (
      tester,
    ) async {
      _setSize(tester, const Size(360, 800));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gặp gỡ'));
      await tester.pumpAndSettle();
      expect(find.text('Cà phê sáng phố cổ'), findsOneWidget);

      await tester.tap(find.text('Đà Lạt').first);
      await tester.pumpAndSettle();
      expect(find.text('Dạo chợ đêm Đà Lạt cùng nhóm mới'), findsOneWidget);
      expect(find.text('Cà phê sáng phố cổ'), findsNothing);

      await tester.tap(find.text('Dạo chợ đêm Đà Lạt cùng nhóm mới'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng ký tham gia'), findsOneWidget);
      expect(find.text('Sao chép tọa độ'), findsOneWidget);

      await tester.tap(find.text('Đăng ký tham gia'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đăng ký'), findsOneWidget);
      expect(find.text('Đã đăng ký tham gia gặp gỡ.'), findsOneWidget);

      // Xả timer 2s của toast.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('sự kiện chỉ gợi ý: không nút Đặt vé, không QR', (
      tester,
    ) async {
      _setSize(tester, const Size(360, 800));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();
      expect(find.text('Đặt vé'), findsNothing);
      expect(find.text('Xem chi tiết'), findsWidgets);

      await tester.pumpWidget(
        _wrap(const EventDetailScreen(eventId: 'ev_hue_1'), prefs),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nghe ca Huế trên sông Hương'), findsOneWidget);
      expect(find.text('Giá vé tham khảo: 250.000đ/vé'), findsOneWidget);
      expect(find.text('Đặt vé'), findsNothing);
      expect(find.text('Tham gia'), findsOneWidget);
      expect(find.text('Quan tâm'), findsOneWidget);
    });

    testWidgets('không tràn ở 320x700 (danh sách + chi tiết + gặp gỡ)', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 700));
      final prefs = await _mockPrefs();
      final guard = _OverflowGuard()..start();

      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();
      await _scrollThrough(tester);

      await tester.pumpWidget(
        _wrap(const EventDetailScreen(eventId: 'ev_hue_1'), prefs),
      );
      await tester.pumpAndSettle();
      await _scrollThrough(tester);

      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gặp gỡ'));
      await tester.pumpAndSettle();
      await _scrollThrough(tester);

      guard.stop(tester, 'Events 320x700');
    });
  });
}
