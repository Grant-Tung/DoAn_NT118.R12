import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';

/// Tab Ghi chú của chuyến Huế mẫu:
/// - Placeholder ô nhập hiện trọn, không bị cắt cạnh nút Thêm.
/// - Mọi ghi chú đều tick được, kể cả ghi chú thứ 3 mẫu
///   ("Quán chè Hẻm mở từ 15:00", không gắn cờ isTodo) — trước đây
///   mục đó mờ và khóa tick.
void main() {
  testWidgets('ghi chú thứ 3 tick được, placeholder không bị cắt', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const TripDetailScreen(tripId: 'trip_hue_2026'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ghi chú'));
    await tester.pumpAndSettle();
    // Cuộn xuống để tab ghi chú vào vùng nhìn.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await tester.pumpAndSettle();

    // Placeholder hiện trọn trong ô nhập.
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    final decoration = tester.widget<TextField>(field).decoration!;
    expect(decoration.hintText, 'Thêm ghi chú / việc cần làm...');
    expect(decoration.hintStyle?.fontSize, lessThanOrEqualTo(13));
    final hint = find.text('Thêm ghi chú / việc cần làm...');
    expect(hint, findsOneWidget);
    expect(
      tester.getRect(hint).width,
      lessThanOrEqualTo(tester.getRect(field).width),
    );

    // Ghi chú thứ 3: checkbox bật (không mờ/khóa) và tick được.
    final thirdNote = find.text('Quán chè Hẻm mở từ 15:00');
    expect(thirdNote, findsOneWidget);
    final tile = find.ancestor(
      of: thirdNote,
      matching: find.byType(CheckboxListTile),
    );
    expect(tile, findsOneWidget);
    expect(tester.widget<CheckboxListTile>(tile).onChanged, isNotNull);
    expect(tester.widget<CheckboxListTile>(tile).value, isFalse);

    final checkbox = find.descendant(
      of: tile,
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(checkbox);
    await tester.pumpAndSettle();
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(tile).value, isTrue);
    expect(tester.takeException(), isNull);
  });
}
