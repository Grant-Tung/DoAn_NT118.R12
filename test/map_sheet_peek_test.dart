import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';

/// Sheet thông tin dưới bản đồ không bao giờ biến mất hẳn: kéo/vuốt
/// xuống hết cỡ hay chạm bản đồ thì vẫn còn mức peek để kéo/chạm mở
/// lại. Regression: trên máy thật, chạm một lát là sheet mất luôn,
/// không cách nào hiện lại.
///
/// Peek cao 208px ở màn 800 (10 đệm + 36 tay cầm + 4 + 66 dòng gợi
/// ý đầu + 12 thở + 80 vùng pill nav): dòng gợi ý đầu nằm trọn
/// trên pill, các dòng còn lại không lộ chữ bị pill che dở dang.
Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(theme: AppTheme.lightTheme, locale: const Locale('vi'), supportedLocales: AppStrings.supportedLocales, localizationsDelegates: GlobalMaterialLocalizations.delegates, home: const MapScreen()),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

DraggableScrollableController _sheetController(WidgetTester tester) => tester
    .widget<DraggableScrollableSheet>(find.byType(DraggableScrollableSheet))
    .controller!;

void main() {
  testWidgets(
    'vuốt sheet xuống hết cỡ + chạm bản đồ: vẫn còn peek, chạm tay cầm mở lại',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      final controller = _sheetController(tester);
      const peek = 208 / 800;
      expect(controller.size, closeTo(peek, 0.01));

      // Ở peek: chỉ một dòng gợi ý, đáy dòng nằm trên mép trên pill
      // nav (800 - 16 - 64 = 720), không dòng nào bị che dở dang.
      final suggestionRows = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('map_suggestion_'),
      );
      expect(suggestionRows, findsOneWidget);
      expect(
        tester.getRect(suggestionRows).bottom,
        lessThanOrEqualTo(720),
        reason: 'Dòng gợi ý đầu ở peek phải nằm trọn trên pill nav',
      );

      // Vuốt mạnh tay cầm xuống nhiều lần (kể cả khi đã ở nấc thấp nhất).
      for (var i = 0; i < 3; i++) {
        final sheetTop = 800 * (1 - controller.size);
        await tester.flingFrom(
          Offset(180, sheetTop + 14),
          const Offset(0, 600),
          2000,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }

      // Chạm vào bản đồ (vùng trống phía trên sheet) chỉ đóng thẻ
      // tóm tắt, không được ẩn sheet.
      await tester.tapAt(const Offset(180, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Sheet vẫn còn mức peek: kích thước >= peek và tay cầm + tiêu
      // đề nằm trọn phía trên thanh điều hướng nổi (đệm đáy shell
      // 104) để luôn nhìn thấy và kéo được.
      expect(controller.size, greaterThanOrEqualTo(peek - 0.001));
      final handle = find.byKey(const ValueKey('map_sheet_handle'));
      expect(handle, findsOneWidget);
      final handleRect = tester.getRect(handle);
      expect(handleRect.top, lessThan(800 - 104));
      expect(handleRect.bottom, lessThanOrEqualTo(800 - 104));
      final titleRect = tester.getRect(find.text('Gợi ý gần đây'));
      expect(titleRect.bottom, lessThanOrEqualTo(800 - 104));

      // Kéo tay cầm lên từ peek mở sheet ra.
      await tester.dragFrom(handleRect.center, const Offset(0, -220));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(controller.size, greaterThan(peek + 0.05));

      // Kéo xuống hết cỡ chỉ thu về peek, tay cầm vẫn còn trên pill.
      final sheetTop = 800 * (1 - controller.size);
      await tester.flingFrom(
        Offset(180, sheetTop + 28),
        const Offset(0, 700),
        2400,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(controller.size, greaterThanOrEqualTo(peek - 0.001));
      expect(controller.size, lessThanOrEqualTo(peek + 0.05));
      expect(tester.getRect(handle).bottom, lessThanOrEqualTo(800 - 104));

      // Chạm tay cầm ở mức peek mở sheet lại.
      await tester.tap(handle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(controller.size, greaterThan(peek + 0.05));
    },
  );
}
