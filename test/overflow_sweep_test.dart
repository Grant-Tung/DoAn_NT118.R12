import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/admin_places/presentation/admin_place_edit_screen.dart';
import 'package:travelplanner/features/auth/presentation/auth_screen.dart';
import 'package:travelplanner/features/admin_places/presentation/admin_places_screen.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/budget/presentation/add_expense_screen.dart';
import 'package:travelplanner/features/budget/presentation/settlement_screen.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/checkin/presentation/checkin_screen.dart';
import 'package:travelplanner/features/events/presentation/events_screen.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';
import 'package:travelplanner/features/explore/presentation/place_detail_screen.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_screen.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/onboarding/presentation/splash_screen.dart';
import 'package:travelplanner/features/passport/presentation/passport_screen.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';
import 'package:travelplanner/features/quest/presentation/quest_screen.dart';
import 'package:travelplanner/features/saved_items/presentation/saved_collections_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/features/stars/presentation/stars_screen.dart';
import 'package:travelplanner/features/travel_book/application/travel_book_provider.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_models.dart';
import 'package:travelplanner/features/travel_book/presentation/travel_book_reader_screen.dart';
import 'package:travelplanner/features/travel_book/presentation/travel_book_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:travelplanner/features/trip_detail/presentation/create_trip_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/features/trip_lookback/presentation/lookback_detail_screen.dart';
import 'package:travelplanner/features/trip_lookback/presentation/lookback_screen.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Quét tràn RenderFlex ("BOTTOM OVERFLOWED BY... PIXELS" / vệt vàng
/// sọc đen) trên 3 viewport điện thoại thật: 360x800, 392x851, 320x700.
///
/// Cách bắt lỗi: ghi đè [FlutterError.onError] trong mỗi test để thu mọi
/// lỗi chứa "overflow" / "RenderFlex", cộng với [tester.takeException]
/// sau mỗi lần pump. Một test cho một viewport, đi qua TẤT CẢ màn rồi
/// mới fail ở cuối — để một lần chạy liệt kê hết chỗ tràn thay vì dừng
/// ở chỗ đầu tiên.
///
/// Hai danh sách: [found] (màn thuộc vòng này — fail khi còn tràn) và
/// [noted] (màn thuộc file của agent khác: Splash/loader, Auth, Feed,
/// TripDetail chế độ Câu chuyện + header chip ngày, SharedTrip Story,
/// Map sheet — chỉ GHI RA LOG, không fail, không sửa trong vòng này).

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

/// Trình đọc sách sau khi đã dựng trang từ trip (không seed bằng
/// override: ProviderScope của sweep được tái dùng qua mọi lần pumpWidget
/// trong cùng 1 test nên container giữ notifier cũ — đổi override giữa
/// chừng không dựng lại notifier. Gọi createFromTrip thật qua notifier
/// rồi mới hiện trình đọc).
class _ReaderWithSeededPages extends ConsumerStatefulWidget {
  const _ReaderWithSeededPages({required this.trip});

  final Trip trip;

  @override
  ConsumerState<_ReaderWithSeededPages> createState() =>
      _ReaderWithSeededPagesState();
}

class _ReaderWithSeededPagesState
    extends ConsumerState<_ReaderWithSeededPages> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(travelBookProvider.notifier).createFromTrip(widget.trip);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(travelBookProvider).pages;
    if (pages.isEmpty) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return const TravelBookReaderScreen();
  }
}

/// Chuỗi lỗi dài kiểu DioException thật trên máy (BAO-CAO-TEST-3: lỗi
/// đăng nhập admin_demo → 401 in nguyên DioException lên màn Auth và
/// tràn 105px). Chỉ dùng để RÀ màn Auth — agent khác đang sửa file đó.
const _longAuthError =
    'Đăng nhập thất bại: DioException [connection error]: The connection '
    'errored: Connection refused to http://127.0.0.1:8000/v1/api/auth/login '
    'because the backend is not reachable, please check adb reverse and '
    'restart the server and try again later with the same account.';

User _adminUser() => const User(
      id: 'u1',
      email: 'admin@demo.local',
      displayName: 'Admin Demo',
      username: 'admin_demo',
      role: 'admin',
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
  description:
      'Hồ Hoàn Kiếm là trái tim của Hà Nội, gắn với truyền thuyết trả gươm năm 1428. '
      'Mặt hồ xanh biếc, tháp Rùa cổ kính giữa hồ, cầu Thê Húc đỏ son dẫn ra đền Ngọc Sơn.',
  accentColor: Colors.blue,
  gallery: [
    'assets/images/places/hanoi_lake.jpg',
    'assets/images/places/hanoi_cathedral.jpg',
    'assets/images/places/halong.jpg',
    'assets/images/places/hue_temple.jpg',
  ],
);

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(
  Widget child,
  SharedPreferences prefs, {
  AuthState? authState,
  Locale locale = const Locale('vi'),
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(authState ?? AuthState(user: _adminUser())),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

/// Trích đúng dòng "A RenderFlex overflowed by N pixels..." từ một
/// FlutterError (dòng đầu của toString() chỉ là header trang trí; các
/// dòng mô tả chung và stack frame — chứa chữ "overflow" trong tên file
/// test — phải loại ra).
/// Đợt 4 — E3: regex cũ `(\d+)` bỏ sót tràn lẻ pixel ("4.2 pixels")
/// Lookback detail tràn đáy 4.2px ở 320x700 đã lọt qua cổng sweep.
final _overflowRe = RegExp(
  r'A RenderFlex overflowed by (\d+(?:\.\d+)?) pixels on the (right|bottom)',
);

List<String> _overflowLines(String text) {
  final flat = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _overflowRe
      .allMatches(flat)
      .map((m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
          'on the ${m.group(2)}.')
      .toList();
}

/// Thu lỗi overflow của một màn: pump + cuộn qua toàn bộ nội dung.
class _Sweep {
  _Sweep(this.tester, this.viewport, this.found, this.noted);

  final WidgetTester tester;
  final String viewport;
  final List<String> found;
  final List<String> noted;
  final List<String> _current = [];
  FlutterExceptionHandler? _oldOnError;

  String _label = '';

  void startCapture([String label = '']) {
    _current.clear();
    _label = label;
    _oldOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final lines = _overflowLines(
        '${details.exceptionAsString()}\n${details.toString()}',
      );
      if (lines.isNotEmpty) {
        _current.addAll(lines);
        // In full diagnostic (creator chain của RenderFlex) ra log để
        // xác định đúng widget gây tràn; bản tóm tắt chỉ giữ dòng pixel.
        // ignore: avoid_print
        print('--- OVERFLOW $viewport | $_label ---\n${details.toString()}');
      } else {
        _oldOnError?.call(details);
      }
    };
  }

  void stopCapture() {
    FlutterError.onError = _oldOnError;
  }

  void drainTakeException(String label, {bool recordOnly = false}) {
    for (var i = 0; i < 10; i++) {
      final Object? e = tester.takeException();
      if (e == null) break;
      _current.addAll(_overflowLines(e.toString()));
    }
    for (final m in _current.toSet()) {
      (recordOnly ? noted : found).add('$viewport | $label | $m');
    }
    _current.clear();
  }

  Future<void> pumpSettled() async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump();
  }

  /// Cuộn xuống hết nội dung (nếu màn cuộn được) rồi cuộn lại đầu.
  Future<void> scrollThrough() async {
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
    for (var i = 0; i < 6; i++) {
      try {
        await tester.drag(scrollables.first, const Offset(0, 500));
      } catch (_) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> tapText(String text) async {
    final f = find.text(text);
    if (f.evaluate().isEmpty) return;
    try {
      await tester.ensureVisible(f.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(f.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    } catch (_) {}
  }

  /// Chạm đúng tab trên cùng của Feed (GestureDetector bọc Text 'Bạn bè';
  /// find.text thẳng có thể trúng chữ 'Bạn bè' khác trong nội dung bài).
  Future<void> tapFeedFriendsTab() async {
    final f = find.ancestor(
      of: find.text('Bạn bè'),
      matching: find.byType(GestureDetector),
    );
    if (f.evaluate().isEmpty) return;
    try {
      await tester.tap(f.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    } catch (_) {}
  }

  Future<void> screen(
    String label,
    Widget child,
    SharedPreferences prefs, {
    bool recordOnly = false,
    Locale locale = const Locale('vi'),
  }) async {
    startCapture(label);
    await tester.pumpWidget(_wrap(child, prefs, locale: locale));
    await pumpSettled();
    await scrollThrough();
    await pumpSettled();
    drainTakeException(label, recordOnly: recordOnly);
    stopCapture();
  }

  /// Như [screen] nhưng chạy thêm [interact] giữa pump đầu và cuộn.
  Future<void> screenWith(
    String label,
    Widget child,
    SharedPreferences prefs,
    Future<void> Function() interact, {
    bool recordOnly = false,
    Locale locale = const Locale('vi'),
  }) async {
    startCapture(label);
    await tester.pumpWidget(_wrap(child, prefs, locale: locale));
    await pumpSettled();
    await interact();
    await scrollThrough();
    await pumpSettled();
    drainTakeException(label, recordOnly: recordOnly);
    stopCapture();
  }
}

Future<void> _runViewport(WidgetTester tester, Size size) async {
  final viewport = '${size.width.toInt()}x${size.height.toInt()}';
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final prefs = await _mockPrefs();
  final found = <String>[];
  final noted = <String>[];
  final sweep = _Sweep(tester, viewport, found, noted);

  // Splash — chỉ pump ~300ms rồi chuyển màn (trước lưới 900ms điều
  // hướng của _bootstrap, tránh context.go ngoài GoRouter).
  sweep.startCapture('Splash');
  await tester.pumpWidget(_wrap(const SplashScreen(), prefs));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  sweep.drainTakeException('Splash', recordOnly: true);
  sweep.stopCapture();

  // Onboarding: đi hết 4 slide.
  await sweep.screenWith(
    'Onboarding',
    const OnboardingScreen(),
    prefs,
    () async {
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byType(PageView), Offset(-size.width, 0));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
      }
    },
  );

  // Auth (đã sửa tràn 105px: lỗi ngắn + bọc scroll — fail khi còn tràn).
  await sweep.screen(
    'Auth',
    const AuthScreen(),
    prefs,
  );
  sweep.startCapture('Auth loi dai');
  await tester.pumpWidget(
    _wrap(
      const AuthScreen(),
      prefs,
      authState: const AuthState(errorMessage: _longAuthError),
    ),
  );
  await sweep.pumpSettled();
  sweep.drainTakeException('Auth loi dai');
  sweep.stopCapture();

  // Feed (đã sửa tràn header 2 tab + 'Top tích cực' ở 320px — fail khi còn tràn).
  await sweep.screenWith(
    'Feed',
    const FeedScreen(),
    prefs,
    () async => sweep.tapFeedFriendsTab(),
  );

  // Chi tiết trip: tab Lịch trình cả 2 chế độ + header chip ngày
  // (đã rà sạch ở cả 3 viewport — fail khi còn tràn).
  await sweep.screenWith(
    'TripDetail Lich trinh (Cau chuyen)',
    const TripDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
    () async {
      await sweep.tapText('Lịch trình gọn');
      await sweep.tapText('Câu chuyện');
      await sweep.tapText('Ngày 2');
      await sweep.tapText('Ngày 3');
      await sweep.tapText('Ngày 1');
    },
  );
  await sweep.screenWith(
    'TripDetail Chi tieu',
    const TripDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
    () async => sweep.tapText('Chi tiêu'),
  );
  await sweep.screenWith(
    'TripDetail Ky niem',
    const TripDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
    () async => sweep.tapText('Kỷ niệm'),
  );
  await sweep.screenWith(
    'TripDetail Ghi chu',
    const TripDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
    () async => sweep.tapText('Ghi chú'),
  );

  // Shared trip Story mode (đã sửa tràn hàng thống kê + 3 pill hành động
  // ở 320px — fail khi còn tràn).
  await sweep.screenWith(
    'SharedTrip Story mode',
    const SharedTripDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
    () async => sweep.tapText('Lịch trình gọn'),
  );

  // Tìm kiếm: gõ từ khóa để hiện đủ 6 chip, bấm từng chip.
  await sweep.screenWith(
    'Search (6 chip)',
    const SearchScreen(),
    prefs,
    () async {
      await tester.enterText(find.byType(TextField).first, 'Huế');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      for (final chip in [
        'Địa điểm',
        'Bài đăng',
        'Người dùng',
        'Món ăn',
        'Chuyến đi',
        'Tất cả',
      ]) {
        await sweep.tapText(chip);
      }
    },
  );

  await sweep.screen('Marketplace', const MarketplaceScreen(), prefs);
  await sweep.screen('Profile', const ProfileScreen(), prefs);
  await sweep.screen('Settings', const SettingsScreen(), prefs);
  await sweep.screen('AdminPlaces list', const AdminPlacesScreen(), prefs);
  await sweep.screen(
    'AdminPlaceEdit',
    const AdminPlaceEditScreen(place: _samplePlace),
    prefs,
  );

  // Check-in: bước 1 + bước 2 (chạm địa điểm đầu tiên để sang bước 2).
  await sweep.screenWith(
    'Checkin buoc 1+2',
    const CheckinScreen(),
    prefs,
    () async {
      final firstPlace = find.byType(ListTile).first;
      if (firstPlace.evaluate().isNotEmpty) {
        try {
          await tester.tap(firstPlace);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));
        } catch (_) {}
      }
    },
  );

  await sweep.screen('Wallet', const WalletScreen(), prefs);

  // 2 màn vừa đổi sang AppEmptyState — rà tràn luôn.
  await sweep.screen('Stars', const StarsScreen(), prefs);
  await sweep.screen(
    'SavedCollections',
    const SavedCollectionsScreen(),
    prefs,
  );

  // Tạo lịch trình 4 bước:
  // đi hết 4 bước, dừng ở Xem lại — KHÔNG bấm "Tạo chuyến đi" vì nó
  // điều hướng bằng GoRouter (không có trong harness test này).
  await sweep.screenWith(
    'CreateTrip 4 buoc',
    const CreateTripScreen(),
    prefs,
    () async {
      await sweep.tapText('Hà Nội');
      await sweep.tapText('Tiếp tục');
      await sweep.tapText('10');
      await sweep.tapText('12');
      await sweep.tapText('Tiếp tục');
      await sweep.tapText('5.000.000 VND');
      await sweep.tapText('Tiếp tục');
      // Đi hết 4 bước thì phải tới màn Xem lại; nếu một cú bấm trượt
      // (vd chọn ngày không ăn) thì fail rõ ở đây thay vì quét lặng.
      expect(find.text('Xem lại'), findsOneWidget);
    },
  );

  // Thêm chi phí: nhập số tiền + chọn nhóm chi phí.
  await sweep.screenWith(
    'AddExpense',
    const AddExpenseScreen(),
    prefs,
    () async {
      await tester.enterText(find.byType(TextField).first, '50000');
      await tester.pump(const Duration(milliseconds: 300));
      await sweep.tapText('Ăn uống');
    },
  );

  // Passport 3 tab (Tổng quan / Bản đồ / Timeline).
  await sweep.screenWith(
    'Passport 3 tab',
    const PassportScreen(),
    prefs,
    () async {
      await sweep.tapText('Bản đồ');
      await sweep.tapText('Timeline');
      await sweep.tapText('Tổng quan');
    },
  );

  // Sách ảnh (Travel book) của trip Huế.
  await sweep.screen(
    'TravelBook',
    const TravelBookScreen(tripId: 'trip_hue_2026'),
    prefs,
  );

  // Đợt 4 — E3: trình đọc sách ảnh — lật qua các trang. Seed trang từ
  // trip mock Huế (không thì màn chỉ hiện empty state, rà không trúng
  // layout trang thật). Dùng runAsync vì getTrips() có delay thật 160ms
  // — await trực tiếp trong testWidgets sẽ treo (đồng hồ fake không trôi
  // khi không có pump).
  final mockTrips =
      await tester.runAsync(() => MockTripRepository().getTrips()) ??
      const [];
  final hueTrip = mockTrips.firstWhere(
    (t) => t.id == 'trip_hue_2026',
    orElse: () => mockTrips.first,
  );
  final readerPages = buildPagesFromTrip(hueTrip);
  await sweep.screenWith(
    'TravelBookReader',
    _ReaderWithSeededPages(trip: hueTrip),
    prefs,
    () async {
      // Phải có PageView thật (đã dựng trang) thì cú lật trang mới có
      // ý nghĩa; fail rõ ở đây thay vì quét lặng màn trống.
      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('1 / ${readerPages.length}'), findsOneWidget);
      final pv = find.byType(PageView);
      for (var i = 0; i < 3; i++) {
        await tester.drag(pv, Offset(-size.width, 0));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Lật ngược lại trang đầu để rà cả chiều ngược.
      for (var i = 0; i < 3; i++) {
        await tester.drag(pv, Offset(size.width, 0));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
      }
    },
  );

  // Đợt 4 — E3: Nhìn lại chuyến đi (mới ở Đợt 3, C9) — danh sách trip
  // đã qua (mock Huế 13–15.11.2026) + chi tiết của trip đó.
  await sweep.screen('Lookback list', const LookbackScreen(), prefs);
  await sweep.screen(
    'Lookback detail',
    const LookbackDetailScreen(tripId: 'trip_hue_2026'),
    prefs,
  );

  // Đợt 4 — E3: chi tiết địa điểm với locale de (tiếng Đức dài nhất
  // trong 12 locale — c11 đã rà riêng, sweep này giữ làm cổng chung).
  await sweep.screenWith(
    'PlaceDetail locale de',
    const PlaceDetailScreen(placeId: 'p_hanoi_1'),
    prefs,
    () async {
      await sweep.tapText('Xem thêm');
      await sweep.tapText('Bản đồ');
      await sweep.tapText('Bài viết');
    },
    locale: const Locale('de'),
  );

  // Quest: danh sách quest (không bấm vào quest để tránh mở màn chơi).
  await sweep.screen('QuestList', const QuestListScreen(), prefs);

  // Events + Meetups: 2 tab Sự kiện / Gặp gỡ.
  await sweep.screenWith(
    'Events 2 tab',
    const EventsScreen(),
    prefs,
    () async => sweep.tapText('Gặp gỡ'),
  );

  // Quyết toán của trip Huế.
  await sweep.screen(
    'Settlement',
    const SettlementScreen(tripId: 'trip_hue_2026'),
    prefs,
  );

  // Map sheet — CHỈ RÀ, KHÔNG SỬA (agent khác đang sửa header + Đặc sản).
  await sweep.screen(
    'Map sheet (chi ra, khong sua)',
    const MapScreen(),
    prefs,
    recordOnly: true,
  );

  if (noted.isNotEmpty) {
    // ignore: avoid_print
    print(
      'OVERFLOW THUOC AGENT KHAC (chi ghi nhan, khong fail):\n${noted.join('\n')}',
    );
  }

  expect(
    found,
    isEmpty,
    reason: 'Tràn RenderFlex còn tồn tại:\n${found.join('\n')}',
  );
}

/// Nạp font BeVietnamPro thật của app trước khi đo.
/// QUAN TRỌNG: `flutter test` mặc định ép mọi chữ dùng font Ahem (mỗi
/// ký tự ASCII rộng đúng 1em — chữ splash 32px đo rộng hơn nhiều so
/// với font thật), nên mọi Row có chữ đều "tràn" giả trên test mà trên
/// máy thật không tràn. Không nạp font thì sweep này vô dụng.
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

/// PathProvider giả: `flutter_map` (tile cache) gọi
/// `getApplicationCacheDirectory()` qua MethodChannel — không có plugin
/// nền tảng trong `flutter test` nên phải fake về thư mục tạm, nếu không
/// màn nào có bản đồ cũng ném MissingPluginException.
class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.tempPath);

  final String tempPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;

  @override
  Future<String?> getApplicationSupportPath() async => tempPath;

  @override
  Future<String?> getApplicationCachePath() async => tempPath;
}

void main() {
  late Directory tempDir;
  late PathProviderPlatform previousPlatform;

  setUpAll(() async {
    await _loadAppFonts();
    tempDir = await Directory.systemTemp.createTemp('overflow-sweep-');
    previousPlatform = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });
  tearDownAll(() async {
    PathProviderPlatform.instance = previousPlatform;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  testWidgets('overflow sweep 360x800', (tester) async {
    await _runViewport(tester, const Size(360, 800));
  });
  testWidgets('overflow sweep 392x851', (tester) async {
    await _runViewport(tester, const Size(392, 851));
  });
  testWidgets('overflow sweep 320x700', (tester) async {
    await _runViewport(tester, const Size(320, 700));
  });
}
