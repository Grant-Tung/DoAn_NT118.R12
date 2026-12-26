import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';

/// Bản đồ & Địa điểm đã lưu:
/// - Pin thường tròn xanh, pin đã lưu giọt nước hồng + tim trắng.
/// - Cụm nút Vị trí tôi / Đã lưu (badge đếm dữ liệu đã lưu thật:
///   3 địa điểm mẫu + 2 quán mẫu của savedItemsProvider, cộng quán
///   trong `tp_v1_saved`).
/// - Sheet Đã lưu lọc Tất cả / Địa điểm / Quán ăn; chạm một mục đóng
///   sheet, hiện thẻ tóm tắt phía trên thanh điều hướng (đáy thẻ ở
///   bottom 104 + đệm hệ thống, trên mép trên pill nav).
/// - Nền bản đồ fallback #E8F0F8 sáng / #132038 tối.
/// - Không tràn ở 360×800 và 320×700.

Future<void> _pumpMap(
  WidgetTester tester, {
  ThemeData? theme,
  bool withLocalSavedFood = true,
}) async {
  SharedPreferences.setMockInitialValues({
    if (withLocalSavedFood)
      LocalDemoStore.savedKey: jsonEncode([
        {
          'id': 'f_dl_3',
          'kind': 'food',
          'name': 'Lẩu gà lá é',
          'city': 'Đà Lạt',
          'image': '',
        },
      ]),
  });
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/map',
    routes: [
      GoRoute(path: '/map', builder: (_, _) => const MapScreen()),
      GoRoute(
        path: '/place/:id',
        builder: (_, state) => Scaffold(
          body: Center(child: Text('place:${state.pathParameters['id']}')),
        ),
      ),
      GoRoute(
        path: '/food/:id',
        builder: (_, state) => Scaffold(
          body: Center(child: Text('food:${state.pathParameters['id']}')),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  // Chờ mock provider tải xong (explore/saved/trips), không phụ thuộc
  // tile mạng: tile lỗi chỉ hiện banner, không chặn luồng đã lưu.
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _openSavedSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('map_saved_button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _savedItem(String id) => find.byKey(ValueKey('map_saved_item_$id'));

/// Đáy thẻ tóm tắt phải nằm trên mép trên pill nav (pill cao 64,
/// cách đáy 16 + đệm hệ thống) và đúng đệm shell 104 + đệm hệ thống.
void _expectCardAboveNav(WidgetTester tester, Size size) {
  final card = find.byKey(const ValueKey('map_summary_card'));
  expect(card, findsOneWidget);
  final bottomPadding = MediaQuery.of(tester.element(find.byType(MapScreen)))
      .padding
      .bottom;
  final cardBottom = tester.getBottomRight(card).dy;
  final pillTop = size.height - 16 - 64 - bottomPadding;
  expect(
    cardBottom,
    lessThan(pillTop),
    reason: 'Đáy thẻ ($cardBottom) phải trên mép trên pill ($pillTop)',
  );
  expect(
    cardBottom,
    closeTo(size.height - 104 - bottomPadding, 1),
    reason: 'Đáy thẻ phải ở bottom 104 + đệm hệ thống',
  );
}

void main() {
  group('Bản đồ & Đã lưu', () {
    testWidgets('360×800: badge đếm đã lưu thật, pin hồng/xanh, sheet lọc, '
        'chạm địa điểm hiện thẻ trên pill, đóng thẻ được', (tester) async {
      const size = Size(360, 800);
      _setSize(tester, size);
      await _pumpMap(tester);

      // Cụm nút góc phải trên + badge 6 (3 địa điểm mẫu + 2 quán
      // mẫu + 1 quán trong tp_v1_saved).
      expect(find.text('Vị trí tôi'), findsOneWidget);
      expect(find.text('Đã lưu'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('map_saved_badge')),
          matching: find.text('6'),
        ),
        findsOneWidget,
      );
      // Pin đã lưu (Hồ Hoàn Kiếm) khác pin thường (Nhà Thờ Lớn).
      expect(
        find.byKey(const ValueKey('map_saved_pin_p_hanoi_1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('map_place_pin_p_hanoi_2')),
        findsOneWidget,
      );
      // Nền fallback sáng khi tile chưa tải/mất mạng.
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(map.options.backgroundColor, const Color(0xFFE8F0F8));

      await _openSavedSheet(tester);
      expect(find.text('Đã lưu (6)'), findsOneWidget);
      expect(_savedItem('p_hanoi_1'), findsOneWidget);
      expect(_savedItem('f_hn_2'), findsOneWidget);

      // Lọc Quán ăn: địa điểm biến mất, quán (kể cả quán local) còn.
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Quán ăn'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(_savedItem('p_hanoi_1'), findsNothing);
      expect(_savedItem('f_hn_2'), findsOneWidget);
      expect(_savedItem('f_hue_4'), findsOneWidget);
      expect(_savedItem('f_dl_3'), findsOneWidget);

      // Lọc Địa điểm: quán biến mất.
      await tester.tap(find.text('Địa điểm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_savedItem('f_hn_2'), findsNothing);
      expect(_savedItem('p_hue_1'), findsOneWidget);

      // Chạm một địa điểm: sheet đóng, thẻ tóm tắt hiện trên pill.
      await tester.tap(_savedItem('p_hue_1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Đã lưu (6)'), findsNothing);
      expect(find.text('Chùa Thiên Mụ'), findsOneWidget);
      expect(find.text('Chi tiết'), findsOneWidget);
      expect(find.text('Thêm vào chuyến'), findsOneWidget);
      _expectCardAboveNav(tester, size);
      expect(tester.takeException(), isNull);

      // Đóng thẻ.
      await tester.tap(find.byKey(const ValueKey('map_summary_close')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('map_summary_card')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('360×800: chạm quán đã lưu -> Thêm vào chuyến mở sheet sẵn có, '
        'Chi tiết mở /food/:id', (tester) async {
      const size = Size(360, 800);
      _setSize(tester, size);
      await _pumpMap(tester);

      await _openSavedSheet(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Quán ăn'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(_savedItem('f_hue_4'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Chè Huế'), findsOneWidget);
      _expectCardAboveNav(tester, size);

      await tester.tap(find.text('Thêm vào chuyến'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Thêm vào chuyến đi'), findsOneWidget);
      // Đóng sheet thêm vào chuyến bằng chạm nền mờ phía trên.
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Thêm vào chuyến đi'), findsNothing);

      await tester.tap(find.text('Chi tiết'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('food:f_hue_4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320×700 tối: nền fallback tối, sheet + thẻ không tràn', (
      tester,
    ) async {
      const size = Size(320, 700);
      _setSize(tester, size);
      await _pumpMap(tester, theme: AppTheme.darkTheme);

      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(map.options.backgroundColor, const Color(0xFF132038));
      expect(find.text('Đã lưu'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _openSavedSheet(tester);
      expect(find.text('Đã lưu (6)'), findsOneWidget);
      await tester.tap(find.text('Địa điểm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      await tester.tap(_savedItem('p_hanoi_1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('map_summary_card')),
          matching: find.text('Hồ Hoàn Kiếm'),
        ),
        findsOneWidget,
      );
      _expectCardAboveNav(tester, size);
      expect(tester.takeException(), isNull);
    });
  });
}
