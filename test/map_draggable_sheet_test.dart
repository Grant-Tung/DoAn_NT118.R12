import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bottom sheet bản đồ kéo được (DraggableScrollableSheet):
/// mặc định chia đôi màn hình (0.5) — nửa trên bản đồ, nửa dưới danh
/// sách; kéo xuống để xem nhiều bản đồ hơn (0.2), kéo lên để xem nhiều
/// danh sách hơn (0.9). Trước đây sheet chỉ có 2 nấc bật/tắt bằng nút
/// nên user tưởng bản đồ "không chia đôi" được.
Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const MapScreen()),
    ),
  );
  // Chờ mock provider tải xong (places/foods/trips).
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

/// Icon mũi tên của sheet (tìm theo key riêng vì nút chọn thành phố ở
/// đầu màn hình cũng dùng Icons.keyboard_arrow_down).
IconData _sheetArrowIcon(WidgetTester tester) {
  final icon = tester.widget<Icon>(
    find.descendant(
      of: find.byKey(const ValueKey('map_sheet_toggle')),
      matching: find.byType(Icon),
    ),
  );
  return icon.icon!;
}

Future<void> _tapSheetToggle(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('map_sheet_toggle')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('Map sheet kéo được — chia đôi bản đồ/danh sách', () {
    testWidgets('mặc định chia đôi màn hình (0.5): nửa bản đồ, nửa danh sách',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);

      final controller = _sheetController(tester);
      expect(controller.isAttached, isTrue);
      expect(controller.size, closeTo(0.5, 0.01));

      // Nửa trên là bản đồ thật, nửa dưới là sheet danh sách.
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.byType(FilterChipRow), findsOneWidget);
      // Mũi tên lúc đầu hướng lên (chưa mở rộng hết).
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_up);
      // Tay cầm + chip lọc + nội dung sheet đều có mặt.
      expect(find.text('Khuya rồi, ăn gì đây?'), findsOneWidget);
      expect(find.text('Điểm đến quanh Hà Nội'), findsOneWidget);
    });

    testWidgets('kéo tay cầm lên -> 0.9, thấy nhiều danh sách hơn',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Tay cầm ở giữa màn hình (đỉnh sheet 0.5 = y 400), kéo lên 300px.
      await tester.dragFrom(const Offset(180, 412), const Offset(0, -300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(_sheetController(tester).size, closeTo(0.9, 0.01));
      // Mở rộng hết cỡ vẫn thấy các mục dưới (Đặc sản, Tour, Lộ trình).
      expect(find.text('Đặc sản Hà Nội có gì ngon?'), findsOneWidget);
      expect(find.text('Tour & hoạt động gần bạn'), findsOneWidget);
      // Mũi tên đổi chiều khi mở rộng.
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_down);
    });

    testWidgets('kéo tay cầm xuống -> 0.2, thấy nhiều bản đồ hơn',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Mở rộng trước rồi kéo xuống 500px (0.9 -> ~0.28 -> snap 0.2).
      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(0.9, 0.01));

      await tester.dragFrom(const Offset(180, 90), const Offset(0, 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(_sheetController(tester).size, closeTo(0.2, 0.01));
      // Thu nhỏ hết cỡ: bản đồ vẫn hiện, sheet chỉ còn tay cầm + chip.
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(FilterChipRow), findsOneWidget);
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_up);
    });

    testWidgets('bấm mũi tên: 0.5 -> 0.9, bấm lại -> 0.2', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      expect(_sheetController(tester).size, closeTo(0.5, 0.01));

      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(0.9, 0.01));

      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(0.2, 0.01));
    });

    testWidgets('không tràn ở 360×800 và 320×700', (tester) async {
      for (final size in [const Size(360, 800), const Size(320, 700)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await _pumpMap(tester);
        // Kéo lên nấc cao nhất rồi kiểm tra tràn.
        await _tapSheetToggle(tester);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
