import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nội dung cuối sheet gợi ý bị thanh nav pill nổi che: pill
/// (shell_scaffold.dart) cao 64, cách đáy 16, bọc SafeArea(top:
/// false) nên mép trên pill nằm ở `bottom 16 + 64 + padding.bottom`
/// hệ thống. Đệm đáy sheet phải đủ để dòng gợi ý cuối cùng cuộn được
/// lên trên mép trên pill và bấm được.

Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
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

/// Scroll view dọc của sheet (phân biệt với hàng chip ngang trên bản đồ).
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
  // Peek -> 0.5 -> 0.85.
  for (var i = 0; i < 2; i++) {
    await tester.tap(find.byKey(const ValueKey('map_sheet_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(_sheetController(tester).size, closeTo(0.85, 0.01));
}

/// Cuộn nội dung sheet tới hết cỡ (maxScrollExtent).
Future<void> _scrollSheetToBottom(WidgetTester tester) async {
  final scrollView = tester.widget<SingleChildScrollView>(_sheetScrollView);
  final controller = scrollView.controller;
  if (controller != null && controller.hasClients) {
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
  }
  for (var i = 0; i < 3; i++) {
    await tester.fling(_sheetScrollView, const Offset(0, -400), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump();
}

/// Dòng gợi ý cuối cùng đang có trong sheet (key map_suggestion_*).
Finder _lastSuggestion(WidgetTester tester) {
  final rows = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('map_suggestion_'),
  );
  expect(rows, findsWidgets);
  return rows.last;
}

void main() {
  group('Map sheet — gợi ý cuối cuộn được lên trên pill nav', () {
    testWidgets('360×800 (đệm đáy hệ thống 24): gợi ý cuối nằm trên '
        'mép trên pill khi cuộn hết cỡ', (tester) async {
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

      final lastBottom = tester.getBottomRight(_lastSuggestion(tester)).dy;
      expect(
        lastBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy gợi ý cuối phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}) để không bị che và '
            'bấm được, hiện tại bottom = $lastBottom',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('320×700 (không đệm đáy): gợi ý cuối nằm trên mép trên '
        'pill khi cuộn hết cỡ, không tràn', (tester) async {
      const size = Size(320, 700);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      await _expandSheet(tester);
      await _scrollSheetToBottom(tester);

      final lastBottom = tester.getBottomRight(_lastSuggestion(tester)).dy;
      expect(
        lastBottom,
        lessThan(_pillTop(tester, size)),
        reason: 'Đáy gợi ý cuối phải nằm trên mép trên pill '
            '(pill top = ${_pillTop(tester, size)}), hiện tại bottom = '
            '$lastBottom',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
