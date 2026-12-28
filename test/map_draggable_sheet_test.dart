import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sheet gợi ý dưới bản đồ kéo được (DraggableScrollableSheet): mặc
/// định chỉ là dải peek ở đáy (208px ở màn cao 800: tay cầm +
/// tiêu đề + trọn dòng gợi ý đầu trên pill nav) để bản đồ chiếm gần hết màn
/// hình; kéo lên xem "Gợi ý gần đây" (0.5 rồi 0.85), kéo xuống chỉ
/// về peek, không biến mất.
Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(theme: AppTheme.lightTheme, locale: const Locale('vi'), supportedLocales: AppStrings.supportedLocales, localizationsDelegates: GlobalMaterialLocalizations.delegates, home: const MapScreen()),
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
  group('Map sheet kéo được — bản đồ là chính, sheet peek', () {
    testWidgets('mặc định peek 208/800: bản đồ toàn màn, tay cầm + tiêu đề gợi ý',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);

      final controller = _sheetController(tester);
      expect(controller.isAttached, isTrue);
      expect(controller.size, closeTo(208 / 800, 0.01));

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.text('Gợi ý gần đây'), findsOneWidget);
      // Mũi tên lúc đầu hướng lên (chưa mở rộng).
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_up);
    });

    testWidgets('kéo tay cầm lên -> mở rộng, thấy danh sách gợi ý',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Tay cầm ở đỉnh sheet peek (sheet cao 208, tay cầm y ~ 620),
      // kéo lên 400px.
      await tester.dragFrom(const Offset(180, 620), const Offset(0, -400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(_sheetController(tester).size, greaterThan(0.5));
      expect(
        find.byKey(const ValueKey('map_suggestion_f_hn_1')),
        findsOneWidget,
      );
    });

    testWidgets('bấm mũi tên: peek -> 0.5 -> 0.85 -> peek', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      expect(_sheetController(tester).size, closeTo(208 / 800, 0.01));

      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(0.5, 0.01));

      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(0.85, 0.01));
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_down);

      await _tapSheetToggle(tester);
      expect(_sheetController(tester).size, closeTo(208 / 800, 0.01));
      expect(_sheetArrowIcon(tester), Icons.keyboard_arrow_up);
    });

    testWidgets('không tràn ở 360×800 và 320×700', (tester) async {
      for (final size in [const Size(360, 800), const Size(320, 700)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await _pumpMap(tester);
        // Mở sheet hết cỡ rồi kiểm tra tràn.
        await _tapSheetToggle(tester);
        await _tapSheetToggle(tester);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
