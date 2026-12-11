import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// nội dung cuối sheet bản đồ bị thanh nav pill nổi che:
/// pill (shell_scaffold.dart) cao 64, cách đáy 16, bọc SafeArea(top:
/// false) nên mép trên pill nằm ở `bottom 16 + 64 + padding.bottom`
/// hệ thống. Đệm đáy sheet phải đủ để mục "Lộ trình theo ngày" cuối
/// sheet cuộn được lên trên mép trên pill và bấm được (chip Ngày
/// 1/2/3, dòng lỗi/trạng thái lộ trình, dropdown chọn chuyến đi).

/// TripNotifier cố định cho test: trả danh sách cho trước, không gọi
/// repository (tránh load async đè state).
class _FixedTripNotifier extends TripNotifier {
  _FixedTripNotifier(this._trips);

  final List<Trip> _trips;

  @override
  List<Trip> build() => _trips;
}

const _testTrip = Trip(
  id: 'trip_test_hue',
  title: 'Huế 3N2D',
  dateRangeLabel: '13.11 → 15.11.2026',
  destinations: ['Huế'],
  dayCount: 3,
  budgetLimitVnd: 12000000,
  inviteCode: 'HUE3N2',
  activities: [],
  expenses: [],
  members: [],
  notes: [],
  memoryLabels: [],
);

Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tripListProvider.overrideWith(
          () => _FixedTripNotifier([_testTrip]),
        ),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const MapScreen()),
    ),
  );
  // Chờ mock provider tải xong (places/foods).
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

DraggableScrollableController _sheetController(WidgetTester tester) =>
    tester
        .widget<DraggableScrollableSheet>(
          find.byType(DraggableScrollableSheet),
        )
        .controller!;

/// Scroll view dọc của sheet (phân biệt với các strip ngang bên trong).
Finder get _sheetScrollView => find.byWidgetPredicate(
  (w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
);

/// Mép trên của pill nav nổi, tính đúng công thức shell_scaffold.dart:
/// pill cao 64, cách đáy 16, cộng đệm đáy hệ thống (SafeArea).
double _pillTop(WidgetTester tester, Size size) {
  final bottomPadding =
      MediaQuery.of(tester.element(find.byType(MapScreen))).padding.bottom;
  return size.height - 16 - 64 - bottomPadding;
}

Future<void> _expandSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('map_sheet_toggle')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(_sheetController(tester).size, closeTo(0.9, 0.01));
}

/// Cuộn nội dung sheet tới hết cỡ (maxScrollExtent) rồi bơm thêm vài
/// lượt để trạng thái async (lộ trình ngày) ổn định.
Future<void> _scrollSheetToBottom(WidgetTester tester) async {
  final scrollView = tester.widget<SingleChildScrollView>(_sheetScrollView);
  final controller = scrollView.controller;
  if (controller != null && controller.hasClients) {
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
  }
  // Đề phòng jumpTo chưa tới đáy (vd: nội dung vừa đổi chiều cao):
  // vuốt thêm vài lần lên trên.
  for (var i = 0; i < 3; i++) {
    await tester.fling(_sheetScrollView, const Offset(0, -400), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump();
}

/// Dòng trạng thái cuối cùng của mục "Lộ trình theo ngày" sau khi đã
/// chọn trip: lỗi tải, đang tải, đủ/không đủ điểm để vẽ — tùy mock
/// route trả về; fallback là chip ngày cuối cùng.
Finder _lastRouteStatusFinder(WidgetTester tester) {
  final exact = [
    'Không tải được lộ trình ngày. Thử chọn ngày khác.',
    'Đang tải lộ trình...',
  ];
  for (final text in exact) {
    final finder = find.text(text);
    if (finder.evaluate().isNotEmpty) return finder;
  }
  for (final part in ['điểm dừng có tọa độ', 'chưa đủ điểm có tọa độ']) {
    final finder = find.textContaining(part);
    if (finder.evaluate().isNotEmpty) return finder;
  }
  return find.text('Ngày 3');
}

void main() {
  group('Map sheet — nội dung cuối cuộn được lên trên pill nav', () {
    testWidgets('360×800 (đệm đáy hệ thống 24): dropdown chọn chuyến đi '
        'nằm trên mép trên pill khi cuộn hết cỡ', (tester) async {
      const size = Size(360, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      await _pumpMap(tester);
      await _expandSheet(tester);
      await _scrollSheetToBottom(tester);

      // Mục cuối sheet khi chưa chọn trip là dropdown chọn chuyến đi.
      final dropdown = find.byType(DropdownButton<String>);
      expect(dropdown, findsOneWidget);
      final dropdownBottom = tester.getBottomRight(dropdown).dy;
      expect(
        dropdownBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy dropdown chọn chuyến đi phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}) để không bị che và '
            'bấm được, hiện tại bottom = $dropdownBottom',
      );
      expect(find.text('Lộ trình theo ngày'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320×700 (không đệm đáy): dropdown chọn chuyến đi nằm '
        'trên mép trên pill khi cuộn hết cỡ, không tràn', (tester) async {
      const size = Size(320, 700);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      await _expandSheet(tester);
      await _scrollSheetToBottom(tester);

      final dropdown = find.byType(DropdownButton<String>);
      expect(dropdown, findsOneWidget);
      final dropdownBottom = tester.getBottomRight(dropdown).dy;
      expect(
        dropdownBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy dropdown chọn chuyến đi phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}), hiện tại bottom = '
            '$dropdownBottom',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('360×800: chọn trip rồi chip Ngày 1/2/3 + dòng trạng thái '
        'lộ trình cuộn lên trên pill và bấm được', (tester) async {
      const size = Size(360, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      await _pumpMap(tester);
      await _expandSheet(tester);
      await _scrollSheetToBottom(tester);

      // Dropdown cuối sheet đã cuộn lên trên pill nên bấm được.
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Huế 3N2D'));
      await tester.pump();
      // Chờ dayRouteProvider tải xong (mock route hoặc lỗi đều được).
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump();

      expect(find.text('Ngày 1'), findsOneWidget);
      expect(find.text('Ngày 2'), findsOneWidget);
      expect(find.text('Ngày 3'), findsOneWidget);

      await _scrollSheetToBottom(tester);

      // Chip ngày cuối + dòng trạng thái lộ trình (dòng cuối cùng của
      // mục) đều phải nằm trên mép trên pill.
      final chipsBottom = tester.getBottomRight(find.text('Ngày 3')).dy;
      expect(
        chipsBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy chip Ngày 3 phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}), hiện tại bottom = '
            '$chipsBottom',
      );
      final status = _lastRouteStatusFinder(tester);
      expect(status, findsOneWidget);
      final statusBottom = tester.getBottomRight(status).dy;
      expect(
        statusBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy dòng trạng thái lộ trình phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}), hiện tại bottom = '
            '$statusBottom',
      );

      // Chip ngày bấm được khi đang ở vị trí đã cuộn lên trên pill.
      // Chạm đổi ngày kích hoạt dayRouteProvider tải lại lộ trình
      // (MockRouteRepository delay ~120ms) nên phải bơm đủ thời gian
      // để timer đó chạy xong, nếu không test fail ở invariant
      // "timer còn pending sau khi dispose".
      await tester.tap(find.text('Ngày 2'));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump();
      expect(find.text('Ngày 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
