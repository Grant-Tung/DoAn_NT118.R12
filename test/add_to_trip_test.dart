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
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/add_to_trip_sheet.dart';
import 'package:travelplanner/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Test cho sheet "Thêm vào chuyến đi" + các nút ⊕ từng chỉ hiện toast
/// "Đã thêm" mà không thêm gì cả (Chi tiết địa điểm, Shared trip gọn,
/// "Mọi người hay đến") và nút × ẩn dải "Top tích cực" ở tab Bạn bè.

class _EmptyTrips extends TripNotifier {
  @override
  List<Trip> build() => const [];
}

User _adminUser() => const User(
      id: 'u1',
      email: 'admin@demo.local',
      displayName: 'Admin Demo',
      username: 'admin_demo',
      role: 'admin',
    );

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(
  Widget child,
  SharedPreferences prefs,
  ProviderContainer container,
) {
  return UncontrolledProviderScope(
    container: container,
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

class _SheetOpener extends ConsumerWidget {
  const _SheetOpener();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => showAddToTripSheet(
            context,
            ref,
            title: 'Hoan Kiem Lake',
            category: 'Tham quan',
          ),
          child: const Text('Mở sheet'),
        ),
      ),
    );
  }
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Cuộn CustomScrollView chính cho tới khi [target] được build rồi hiện
/// hẳn ra. Không dùng `scrollUntilVisible`: tham số `scrollable` của nó
/// đòi finder của `Scrollable` (CustomScrollView không phải Scrollable),
/// còn để mặc định thì lỗi "Too many elements" vì màn có nhiều ListView
/// ngang lồng trong.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 12 && target.evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -500),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_loadAppFonts);

  testWidgets('sheet them dia diem vao trip + ngay da chon', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(_wrap(const _SheetOpener(), prefs, container));
    await _pumpSettled(tester);

    // TripNotifier.build() trả [] rồi tải mock async (delay 160ms).
    // KHÔNG await load() trực tiếp: trong testWidgets, Future.delayed
    // chạy trên fake async và chỉ trôi khi pump — await trực tiếp sẽ
    // treo test. Đọc provider để kích hoạt load rồi pump cho trôi.
    expect(container.read(tripListProvider), isEmpty);
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(tripListProvider), isNotEmpty);

    await tester.tap(find.text('Mở sheet'));
    await _pumpSettled(tester);
    expect(find.text('Thêm vào chuyến đi'), findsOneWidget);
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);

    await tester.tap(find.text('Huế 3N2D 2026'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ngày 1'), findsOneWidget);

    final before =
        container.read(tripListProvider).first.activities.length;
    await tester.tap(find.text('Ngày 1'));
    await _pumpSettled(tester);

    // Sheet đóng lại sau khi thêm.
    expect(find.text('Thêm vào chuyến đi'), findsNothing);

    // Hoạt động thật sự có trong trip (không chỉ toast "Đã thêm").
    final hue = container.read(tripListProvider).first;
    expect(hue.activities.length, before + 1);
    final added = hue.activities.last;
    expect(added.title, 'Hoan Kiem Lake');
    expect(added.category, 'Tham quan');
    expect(added.dayIndex, 1);
  });

  testWidgets('sheet bao ro khi chua co chuyen di nao', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final prefs = await _mockPrefs();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(AuthState(user: _adminUser())),
        ),
        tripListProvider.overrideWith(_EmptyTrips.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(const _SheetOpener(), prefs, container));
    await _pumpSettled(tester);

    await tester.tap(find.text('Mở sheet'));
    await _pumpSettled(tester);
    expect(find.textContaining('chưa có chuyến đi nào'), findsOneWidget);
    expect(find.text('Tạo lịch trình'), findsOneWidget);
    // Không bấm "Tạo lịch trình": nó gọi context.push (cần GoRouter).
  });

  testWidgets('Shared trip: nut + them that + an nut sau khi them',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(
      _wrap(const SharedTripDetailScreen(tripId: 'trip_hue_2026'), prefs,
          container),
    );
    await _pumpSettled(tester);

    // Toggle nằm trong CustomScrollView (sliver build lười): cuộn tới
    // khi nó hiện ra rồi mới bấm.
    await _scrollTo(tester, find.text('Lịch trình gọn'));
    await tester.tap(find.text('Lịch trình gọn'));
    await _pumpSettled(tester);

    // Sau khi bấm toggle, danh sách gọn nằm dưới toggle (ngoài
    // viewport): cuộn xuống để các hàng được build.
    await _scrollTo(tester, find.textContaining('Cảng hàng không'));

    // Danh sách gọn build lười (chỉ các hàng trong viewport mới có
    // widget): đếm số ⊕ đang hiện thay vì giả định đủ 10 hàng.
    final visibleBefore =
        find.byIcon(Icons.add_circle_outline).evaluate().length;
    expect(visibleBefore, greaterThan(0));

    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await _pumpSettled(tester);
    expect(find.text('Thêm vào chuyến đi'), findsOneWidget);

    // Tiêu đề "Huế 3N2D 2026" vừa có trong sheet vừa có trên màn nền
    // phía sau — bấm đúng hàng trong BottomSheet.
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Huế 3N2D 2026'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Ngày 1'));
    await _pumpSettled(tester);

    // Nút ⊕ của điểm vừa thêm biến mất:
    // số ⊕ đang hiện giảm đúng 1, toast "Đã thêm" hiện ra, và hoạt
    // động có thật trong trip.
    expect(
      find.byIcon(Icons.add_circle_outline).evaluate().length,
      visibleBefore - 1,
    );
    expect(find.text('Đã thêm'), findsOneWidget);
    final hue = container.read(tripListProvider).first;
    // Tiêu đề đầy đủ trong mock (trước đây _day1Stops hardcode bị cắt
    // ngắn thành "Cảng hàng không Quốc tế").
    expect(
      hue.activities.any(
        (a) => a.title == 'Cảng hàng không Quốc tế Phú Bài',
      ),
      isTrue,
    );
    // Cho timer tự tắt toast (2s) chạy xong, tránh "Timer is still
    // pending" khi test kết thúc.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Moi nguoi hay den: nut + them that vao trip hien tai',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(
      _wrap(const TripDetailScreen(tripId: 'trip_hue_2026'), prefs,
          container),
    );
    await _pumpSettled(tester);

    await _scrollTo(tester, find.text('Lịch trình gọn'));
    await tester.tap(find.text('Lịch trình gọn'));
    await _pumpSettled(tester);

    await _scrollTo(tester, find.text('Mọi người hay đến'));
    await _pumpSettled(tester);

    // Nút ⊕ đầu tiên KHÔNG phải FAB: bỏ qua icon + nằm trong
    // FloatingActionButton, lấy icon + của card địa điểm.
    final adds = find.byIcon(Icons.add).evaluate().where((e) {
      var inFab = false;
      e.visitAncestorElements((a) {
        if (a.widget is FloatingActionButton) inFab = true;
        return true;
      });
      return !inFab;
    }).toList();
    expect(adds, isNotEmpty);
    await tester.tap(find.byWidget(adds.first.widget));
    await _pumpSettled(tester);

    expect(find.text('Đã thêm'), findsOneWidget);
    final hue = container
        .read(tripListProvider)
        .firstWhere((t) => t.id == 'trip_hue_2026');
    expect(
      hue.activities.any((a) => a.title == 'Hoan Kiem Lake'),
      isTrue,
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Ban be: nut X an dai Top tich cuc', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(_wrap(const FeedScreen(), prefs, container));
    await _pumpSettled(tester);

    final friendsTab = find.ancestor(
      of: find.text('Bạn bè'),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(friendsTab.first);
    await _pumpSettled(tester);
    expect(find.text('Top tích cực tuần này'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).first);
    await _pumpSettled(tester);
    expect(find.text('Top tích cực tuần này'), findsNothing);
  });
}
