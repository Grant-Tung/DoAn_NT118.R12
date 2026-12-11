import 'dart:io';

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
import 'package:travelplanner/features/admin_places/application/admin_places_provider.dart';
import 'package:travelplanner/features/admin_places/data/admin_places_repository.dart';
import 'package:travelplanner/features/admin_places/presentation/admin_place_edit_screen.dart';
import 'package:travelplanner/features/admin_places/presentation/admin_places_screen.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/events/data/events_models.dart';
import 'package:travelplanner/features/events/data/events_repository.dart';
import 'package:travelplanner/features/events/presentation/events_screen.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';
import 'package:travelplanner/features/travel_book/application/travel_book_provider.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_models.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_pdf.dart';
import 'package:travelplanner/features/travel_book/presentation/travel_book_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Đợt 2 — nhóm A19 (Events/Meetups) + A20 (Travel book) + A21
/// (Admin places): hành vi quan trọng + quét tràn RenderFlex ở 3 viewport
/// 360x800 / 392x851 / 320x700 (mẫu `overflow_sweep_test.dart`:
/// nạp font BeVietnamPro thật trước khi đo, thu lỗi overflow qua
/// FlutterError.onError + takeException).

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

User _adminUser() => const User(
  id: 'u1',
  email: 'admin@demo.local',
  displayName: 'Admin Demo',
  username: 'admin_demo',
  role: 'admin',
);

User _normalUser() => const User(
  id: 'u2',
  email: 'user@demo.local',
  displayName: 'User Demo',
  username: 'demo',
  role: 'user',
);

const _samplePlace = PlaceSummary(
  id: 'p_hanoi_1',
  name: 'Hồ Hoàn Kiếm',
  city: 'Hà Nội',
  category: 'Tham quan',
  address: 'Hàng Trống, Hoàn Kiếm, Hà Nội',
  rating: 4.8,
  reviewCount: 1234,
  lat: 21.0278,
  lng: 105.8342,
  openHours: 'Cả ngày',
  description: 'Hồ Hoàn Kiếm là trái tim của Hà Nội.',
  accentColor: Colors.blue,
  gallery: ['assets/images/places/hanoi_lake.jpg'],
);

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

/// Repo sự kiện giả: chi tiết ev_mock_1 đã có user u1 tham gia (going)
/// để kiểm tra trạng thái "Đã tham gia" ở màn chi tiết.
class _JoinedEventsRepo extends MockEventsRepository {
  @override
  Future<({List<EventAttendee> attendees, EventItem event})> getEvent(
    String eventId,
  ) async {
    final base = await super.getEvent(eventId);
    return (
      event: base.event,
      attendees: const [
        EventAttendee(
          id: 'a1',
          eventId: 'ev_mock_1',
          userId: 'u1',
          status: 'going',
        ),
      ],
    );
  }
}

/// PathProvider giả: thư mục tạm thật của máy test để `exportPdf` ghi
/// được file (trong `flutter test` không có MethodChannel thật).
class _FakePathProviderPlatform extends PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async => Directory.systemTemp.path;
}

Widget _wrap(
  Widget child,
  SharedPreferences prefs, {
  User? user,
  // `Override` không export public ở Riverpod 3.x nên để List thô.
  List extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(AuthState(user: user ?? _adminUser())),
      ),
      ...extraOverrides,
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
  r'A RenderFlex overflowed by (\d+) pixels on the (right|bottom)',
);

/// Thu lỗi overflow trong lúc pump/cuộn 1 màn; fail ở cuối test.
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
            (m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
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
        _overflowRe.allMatches(flat).map(
          (m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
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

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

  const viewports = [
    Size(360, 800),
    Size(392, 851),
    Size(320, 700),
  ];

  group('A19 Events', () {
    test('EventItem parse attendeeCount (có/không field đều chịu được)', () {
      final withCount = EventItem.fromJson({
        'id': 'e1',
        'title': 'Test',
        'startTime': '2026-12-20T09:00:00',
        'endTime': '2026-12-20T11:00:00',
        'attendeeCount': 12,
      });
      expect(withCount.attendeeCount, 12);
      // Backend EventOut hiện không trả count -> null, UI ẩn dòng số người.
      final noCount = EventItem.fromJson({
        'id': 'e2',
        'title': 'Test',
        'startTime': '2026-12-20T09:00:00',
        'endTime': '2026-12-20T11:00:00',
      });
      expect(noCount.attendeeCount, isNull);
    });

    testWidgets('danh sách: lọc theo thành phố + tab Gặp gỡ + sheet meetup',
        (tester) async {
      final prefs = await _mockPrefs();
      await _setViewport(tester, const Size(360, 800));
      final guard = _OverflowGuard()..start();
      await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
      await tester.pumpAndSettle();

      // Mock có 2 sự kiện; cả 2 đều nằm trong /events/mine -> "Đã tham gia".
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsOneWidget);
      expect(find.text('Chợ đêm Đà Lạt — săn đồ len'), findsOneWidget);
      expect(find.text('Đã tham gia'), findsNWidgets(2));

      // Lọc Đà Lạt -> chỉ còn 1 sự kiện.
      await tester.tap(find.text('Đà Lạt'));
      await tester.pumpAndSettle();
      expect(find.text('Chợ đêm Đà Lạt — săn đồ len'), findsOneWidget);
      expect(
        find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'),
        findsNothing,
      );

      // Tab Gặp gỡ: chạm vào mở sheet chi tiết + sao chép tọa độ.
      // Có 2 chip "Tất cả" (thành phố + loại), chip thành phố đứng trước.
      await tester.tap(find.text('Tất cả').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gặp gỡ'));
      await tester.pumpAndSettle();
      expect(find.text('Cà phê sáng phố cổ'), findsOneWidget);
      await tester.tap(find.text('Cà phê sáng phố cổ'));
      await tester.pumpAndSettle();
      expect(find.text('Sao chép tọa độ'), findsOneWidget);
      // Clipboard thật không có trong `flutter test` (Future treo mãi)
      // mock kênh platform để nút sao chép chạy hết luồng.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.text('Sao chép tọa độ'));
      await tester.pumpAndSettle();
      expect(find.text('Đã sao chép tọa độ.'), findsOneWidget);

      await _scrollThrough(tester);
      // Xả timer 2s của toast trước khi kết thúc test.
      await tester.pump(const Duration(seconds: 3));
      guard.stop(tester, 'Events 360x800');
    });

    testWidgets('chi tiết: số người tham gia + nút Tham gia gọi API',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(const EventDetailScreen(eventId: 'ev_mock_1'), prefs),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chạy bộ quanh Hồ Gươm sáng thứ 7'), findsOneWidget);
      // Hero ảnh đẩy dòng người tham gia xuống dưới fold ở viewport mặc định.
      await tester.scrollUntilVisible(
        find.text('0 người tham gia · 0 người quan tâm'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('0 người tham gia · 0 người quan tâm'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Tham gia'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tham gia'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đăng ký tham gia.'), findsOneWidget);
      // Xả timer 2s của toast trước khi kết thúc test.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('chi tiết: đã tham gia thì nút hiện "Đã tham gia" + khóa',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(
          const EventDetailScreen(eventId: 'ev_mock_1'),
          prefs,
          extraOverrides: [
            eventsRepositoryProvider.overrideWithValue(_JoinedEventsRepo()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('1 người tham gia · 0 người quan tâm'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 người tham gia · 0 người quan tâm'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Đã tham gia'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final joinBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Đã tham gia'),
      );
      expect(joinBtn.onPressed, isNull);
      // Nút Quan tâm vẫn bấm được để đổi trạng thái.
      final interestBtn = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Quan tâm'),
      );
      expect(interestBtn.onPressed, isNotNull);
    });

    for (final size in viewports) {
      testWidgets('không tràn ở ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final prefs = await _mockPrefs();
        await _setViewport(tester, size);
        final guard = _OverflowGuard()..start();
        await tester.pumpWidget(_wrap(const EventsScreen(), prefs));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gặp gỡ'));
        await tester.pumpAndSettle();
        await _scrollThrough(tester);
        await tester.pumpWidget(
          _wrap(const EventDetailScreen(eventId: 'ev_mock_1'), prefs),
        );
        await tester.pumpAndSettle();
        await _scrollThrough(tester);
        guard.stop(
          tester,
          'Events ${size.width.toInt()}x${size.height.toInt()}',
        );
      });
    }
  });

  group('A20 Travel book', () {
    test('buildPagesFromTrip: bìa + thống kê + 1 trang/ngày + kỷ niệm', () async {
      final trips = await MockTripRepository().getTrips();
      final hue = trips.firstWhere((t) => t.id == 'trip_hue_2026');
      final pages = buildPagesFromTrip(hue);
      expect(pages.first.layout, 'cover');
      expect(pages.first.slots.first.title, hue.title);
      expect(pages.first.slots.first.subtitle, hue.dateRangeLabel);
      expect(pages[1].layout, 'stats');
      expect(
        pages.where((p) => p.layout == 'day').length,
        hue.dayCount,
      );
      expect(pages.last.layout, 'memories');
      expect(pages.length, 6);
    });

    test('buildTravelBookPdf sinh file PDF mở được', () async {
      final trips = await MockTripRepository().getTrips();
      final hue = trips.firstWhere((t) => t.id == 'trip_hue_2026');
      final bytes = await buildTravelBookPdf(
        hue,
        buildPagesFromTrip(hue),
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('exportPdf ghi file thật vào thư mục tạm (provider)', () async {
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FakePathProviderPlatform();
      addTearDown(() => PathProviderPlatform.instance = previous);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final trips = await MockTripRepository().getTrips();
      final hue = trips.firstWhere((t) => t.id == 'trip_hue_2026');
      final notifier = container.read(travelBookProvider.notifier);
      await notifier.createFromTrip(hue);
      final path = await notifier.exportPdf(hue);
      expect(path, isNotNull);
      final file = File(path!);
      expect(file.existsSync(), isTrue);
      final bytes = await file.readAsBytes();
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      await file.delete();
    });

    testWidgets('xuất PDF: bấm nút -> ghi file + chia sẻ qua share_plus',
        (tester) async {
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FakePathProviderPlatform();
      addTearDown(() => PathProviderPlatform.instance = previous);
      // share_plus thật không có trong `flutter test` — mock kênh để
      // `SharePlus.instance.share` hoàn thành thay vì treo.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        (MethodCall call) async => 'dev.fluttercommunity.plus/share/unavailable',
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          null,
        ),
      );
      final prefs = await _mockPrefs();
      await _setViewport(tester, const Size(360, 800));
      await tester.pumpWidget(
        _wrap(const TravelBookScreen(tripId: 'trip_hue_2026'), prefs),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Xuất PDF'));
      await tester.pumpAndSettle();
      // Chuỗi xuất PDF có IO thật (ghi file) — IO thật không hoàn thành
      // trong FakeAsync của `flutter test` nên tap + chờ phải chạy trong
      // runAsync (đã kiểm chứng: không có runAsync thì file không ghi
      // xong, toast không hiện).
      await tester.runAsync(() async {
        await tester.tap(find.text('Xuất PDF'), warnIfMissed: false);
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('Đã xuất PDF'), findsOneWidget);
      // Xả timer 2s của toast trước khi kết thúc test.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('không trip -> empty state AppEmptyState', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const TravelBookScreen(), prefs));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có sách ảnh'), findsOneWidget);
      expect(find.text('Tạo sách từ "Huế 3N2D 2026"'), findsNothing);
    });

    for (final size in viewports) {
      testWidgets(
          'tạo sách + đọc bằng PageView, lật trang được, không tràn ở '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final prefs = await _mockPrefs();
        await _setViewport(tester, size);
        final guard = _OverflowGuard()..start();
        await tester.pumpWidget(
          _wrap(const TravelBookScreen(tripId: 'trip_hue_2026'), prefs),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tạo sách từ "Huế 3N2D 2026"').first);
        await tester.pumpAndSettle();
        expect(find.text('Các trang (6)'), findsOneWidget);
        // Nút Xuất DOCX thật (Đợt 3/C6: POST /book/export-docx phía server).
        expect(find.text('Xuất DOCX'), findsOneWidget);

        // Mở trình đọc từ nút Đọc sách -> bìa trip + chỉ số 1/6.
        await tester.tap(find.text('Đọc sách'));
        await tester.pumpAndSettle();
        expect(find.text('Huế 3N2D 2026'), findsWidgets);
        expect(find.text('1 / 6'), findsOneWidget);

        // Vuốt sang trang 2 (thống kê).
        await tester.drag(find.byType(PageView), const Offset(-400, 0));
        await tester.pumpAndSettle();
        expect(find.text('2 / 6'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(PageView),
            matching: find.text('Thống kê chuyến đi'),
          ),
          findsOneWidget,
        );

        // Nút › sang trang 3, nút ‹ quay lại trang 2.
        await tester.tap(find.byTooltip('Trang sau'));
        await tester.pumpAndSettle();
        expect(find.text('3 / 6'), findsOneWidget);
        await tester.tap(find.byTooltip('Trang trước'));
        await tester.pumpAndSettle();
        expect(find.text('2 / 6'), findsOneWidget);

        await _scrollThrough(tester);
        guard.stop(
          tester,
          'TravelBook ${size.width.toInt()}x${size.height.toInt()}',
        );
      });
    }
  });

  group('A21 Admin places', () {
    test('provider validate: mô tả > 5000 ký tự + ảnh > 20', () async {
      final repo = MockAdminPlacesRepository();
      final container = ProviderContainer(
        overrides: [
          adminPlacesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(adminPlacesProvider.notifier);

      final tooLong = await notifier.updatePlace(
        placeId: 'p_hanoi_1',
        description: 'x' * 5001,
      );
      expect(tooLong, isNull);
      expect(
        container.read(adminPlacesProvider).error,
        'Mô tả tối đa 5000 ký tự.',
      );

      final tooManyImages = await notifier.updatePlace(
        placeId: 'p_hanoi_1',
        images: List.generate(21, (i) => 'img_$i.jpg'),
      );
      expect(tooManyImages, isNull);
      expect(container.read(adminPlacesProvider).error, 'Tối đa 20 ảnh.');

      // Giới hạn đúng (5000 ký tự, 20 ảnh) thì lưu được.
      final ok = await notifier.updatePlace(
        placeId: 'p_hanoi_1',
        description: 'y' * 5000,
        images: List.generate(20, (i) => 'img_$i.jpg'),
      );
      expect(ok?.description.length, 5000);
      expect(ok?.gallery.length, 20);
      expect(container.read(adminPlacesProvider).error, isNull);
    });

    testWidgets('user thường bị chặn (chỉ thấy thông báo, không ô tìm kiếm)',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(const AdminPlacesScreen(), prefs, user: _normalUser()),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Chỉ tài khoản admin mới xem được mục này.'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('admin tìm được + empty state + xóa tìm kiếm',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AdminPlacesScreen(), prefs));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hoan Kiem');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Hoan Kiem Lake'), findsOneWidget);

      // Không tìm thấy -> AppEmptyState + nút Xóa tìm kiếm.
      await tester.enterText(find.byType(TextField), 'zzz-khong-co-dia-diem');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy địa điểm nào'), findsOneWidget);
      await tester.tap(find.text('Xóa tìm kiếm'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Hoan Kiem Lake'), findsOneWidget);
    });

    testWidgets('màn sửa: bộ đếm ký tự hiển thị đúng độ dài mô tả',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(const AdminPlaceEditScreen(place: _samplePlace), prefs),
      );
      await tester.pumpAndSettle();
      expect(find.text('36/5000 ký tự'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Mô tả mới');
      await tester.pump();
      expect(find.text('9/5000 ký tự'), findsOneWidget);
    });

    testWidgets('màn sửa: lưu xong toast "Đã lưu" + danh sách cập nhật',
        (tester) async {
      final prefs = await _mockPrefs();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(
            () => _FakeAuthNotifier(AuthState(user: _adminUser())),
          ),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/admin/places',
        routes: [
          GoRoute(
            path: '/admin/places',
            builder: (_, _) => const AdminPlacesScreen(),
          ),
          GoRoute(
            path: '/admin/places/:placeId',
            builder: (_, state) =>
                AdminPlaceEditScreen(place: state.extra as PlaceSummary),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mở màn sửa từ danh sách.
      await tester.tap(find.text('Hoan Kiem Lake'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu thay đổi'), findsOneWidget);

      // Sửa mô tả + lưu -> toast "Đã lưu", quay lại danh sách đã cập nhật.
      // Ô mô tả là TextField duy nhất TRONG màn sửa (màn danh sách phía
      // dưới vẫn còn TextField tìm kiếm trong cây widget).
      final descField = find.descendant(
        of: find.byType(AdminPlaceEditScreen),
        matching: find.byType(TextField),
      );
      await tester.enterText(descField, 'Mô tả đã sửa bởi admin');
      await tester.pump();
      expect(find.text('22/5000 ký tự'), findsOneWidget);
      await tester.ensureVisible(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Đã lưu'), findsOneWidget);
      expect(find.text('Hoan Kiem Lake'), findsOneWidget);
      expect(
        container.read(adminPlacesProvider).lastUpdated?.description,
        'Mô tả đã sửa bởi admin',
      );
      // Xả timer 2s của toast trước khi kết thúc test.
      await tester.pump(const Duration(seconds: 3));
    });

    for (final size in viewports) {
      testWidgets('không tràn ở ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final prefs = await _mockPrefs();
        await _setViewport(tester, size);
        final guard = _OverflowGuard()..start();
        await tester.pumpWidget(_wrap(const AdminPlacesScreen(), prefs));
        await tester.pumpAndSettle();
        await _scrollThrough(tester);
        await tester.pumpWidget(
          _wrap(const AdminPlaceEditScreen(place: _samplePlace), prefs),
        );
        await tester.pumpAndSettle();
        await _scrollThrough(tester);
        guard.stop(
          tester,
          'AdminPlaces ${size.width.toInt()}x${size.height.toInt()}',
        );
      });
    }
  });
}
