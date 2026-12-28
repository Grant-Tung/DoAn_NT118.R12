import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';

/// Map tối giản: bản đồ là chính, app là phụ.
/// - Không còn tab Bạn bè/Sự kiện, thẻ chuyến sắp tới, các mục dài
///   "Khuya rồi, ăn gì đây?"/"Điểm đến quanh..."/"Đặc sản...".
/// - Chip Quán ăn/Ăn đêm/Cà phê/Điểm tham quan lọc ghim + gợi ý,
///   bấm lại bỏ lọc.
/// - Chạm ghim hiện thẻ nhỏ có nút Chỉ đường mở Google Maps.
Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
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
        theme: AppTheme.lightTheme,
        locale: const Locale('vi'),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Finder _suggestion(String id) => find.byKey(ValueKey('map_suggestion_$id'));

/// Ở peek sheet chỉ build dòng gợi ý đầu tiên; muốn kiểm tra các dòng
/// còn lại phải mở sheet lên trước.
Future<void> _expandSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('map_sheet_toggle')));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('mapDirectionsUri là deep link Google Maps theo tọa độ', () {
    final uri = mapDirectionsUri(21.0285, 105.8542);
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/dir/');
    expect(uri.queryParameters['api'], '1');
    expect(uri.queryParameters['destination'], '21.0285,105.8542');
  });

  group('Map tối giản', () {
    testWidgets('không còn tab Bạn bè/Sự kiện/thẻ chuyến/mục dài, '
        'chỉ có chip lọc + Gợi ý gần đây', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);

      expect(find.text('Bạn bè'), findsNothing);
      expect(find.text('Sự kiện'), findsNothing);
      expect(find.text('Đề xuất'), findsNothing);
      expect(find.text('Khuya rồi, ăn gì đây?'), findsNothing);
      expect(find.textContaining('Điểm đến quanh'), findsNothing);
      expect(find.textContaining('có gì ngon?'), findsNothing);
      expect(find.textContaining('Khởi hành sau'), findsNothing);
      expect(find.text('Lộ trình theo ngày'), findsNothing);

      for (final label in ['Quán ăn', 'Ăn đêm', 'Cà phê', 'Điểm tham quan']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Gợi ý gần đây'), findsOneWidget);
      // Header vẫn giữ chọn thành phố + tìm địa điểm.
      expect(find.text('Hà Nội'), findsOneWidget);
      expect(find.text('Tìm địa điểm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chip lọc đổi gợi ý + ghim, bấm lại bỏ lọc', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Chưa lọc: có cả quán lẫn địa điểm trong gợi ý/ghim.
      expect(_suggestion('f_hn_1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('map_place_pin_p_hanoi_2')),
        findsOneWidget,
      );

      // Cà phê: chỉ còn quán nhãn Cà phê (Cà phê trứng Giảng).
      // Cuộn chip vào vùng nhìn thấy vì font test rộng hơn BeVietnamPro.
      final coffeeChip = find.byKey(const ValueKey('map_filter_chip_2'));
      await tester.ensureVisible(coffeeChip);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(coffeeChip);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_suggestion('f_hn_5'), findsOneWidget);
      expect(_suggestion('f_hn_1'), findsNothing);
      expect(find.byKey(const ValueKey('map_food_pin_f_hn_5')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('map_place_pin_p_hanoi_2')),
        findsNothing,
      );

      // Ăn đêm: quán nhãn Ăn đêm.
      final nightChip = find.byKey(const ValueKey('map_filter_chip_1'));
      await tester.ensureVisible(nightChip);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(nightChip);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_suggestion('f_hn_3'), findsOneWidget);
      expect(_suggestion('f_hn_5'), findsNothing);

      // Bấm lại chip đang chọn: hiện tất cả trở lại (mở sheet vì ở
      // peek chỉ dòng gợi ý đầu tiên được build).
      await tester.tap(nightChip);
      await tester.pump(const Duration(milliseconds: 300));
      await _expandSheet(tester);
      expect(_suggestion('f_hn_1'), findsOneWidget);
      expect(_suggestion('f_hn_5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tìm kiếm trên bản đồ lọc cả quán ăn', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Mở sheet để thấy cả gợi ý không phải dòng đầu ở peek.
      await _expandSheet(tester);
      expect(_suggestion('f_hn_1'), findsOneWidget);
      expect(_suggestion('f_hn_5'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Giảng');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_suggestion('f_hn_5'), findsOneWidget);
      expect(_suggestion('f_hn_1'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chạm ghim hiện thẻ nhỏ có nút Chỉ đường', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      await tester.tap(
        find.byKey(const ValueKey('map_place_pin_p_hanoi_2')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const ValueKey('map_summary_card')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('map_directions_button')),
        findsOneWidget,
      );
      expect(find.text('Chỉ đường'), findsOneWidget);
      expect(find.text('Chi tiết'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'thẻ địa điểm hiện: sheet gợi ý ẩn hẳn không lộ nội dung bị che, '
      'hai nút cùng cao một dòng ở 320px, đóng thẻ sheet trở lại',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await _pumpMap(tester);
        expect(find.byKey(const ValueKey('map_sheet_handle')), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('map_place_pin_p_hanoi_2')),
          warnIfMissed: false,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final card = find.byKey(const ValueKey('map_summary_card'));
        expect(card, findsOneWidget);
        // Sheet gợi ý ẩn hẳn: không còn tay cầm, tiêu đề hay dòng
        // gợi ý nào lộ phía sau thẻ/thanh điều hướng.
        expect(find.byKey(const ValueKey('map_sheet_handle')), findsNothing);
        expect(find.text('Gợi ý gần đây'), findsNothing);
        expect(_suggestion('f_hn_1'), findsNothing);
        // Thẻ nằm trọn phía trên vùng thanh điều hướng (đệm đáy 104).
        expect(tester.getRect(card).bottom, lessThanOrEqualTo(700 - 104 + 1));

        // Hai nút cùng chiều cao, chữ một dòng.
        final addBtn = find.byKey(const ValueKey('map_summary_add_to_trip'));
        final detailBtn = find.byKey(const ValueKey('map_summary_detail'));
        expect(tester.getSize(addBtn).height, tester.getSize(detailBtn).height);
        expect(
          tester.getRect(find.text('Thêm vào chuyến đi')).height,
          lessThan(24),
        );
        expect(tester.takeException(), isNull);

        // Đóng thẻ: sheet gợi ý trở lại ở mức peek.
        await tester.tap(find.byKey(const ValueKey('map_summary_close')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(card, findsNothing);
        expect(find.byKey(const ValueKey('map_sheet_handle')), findsOneWidget);
        expect(find.text('Gợi ý gần đây'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('bấm gợi ý hiện thẻ, Chi tiết mở chi tiết quán', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      // Mở sheet lên nửa màn để dòng gợi ý đầu tiên bấm được.
      await tester.tap(find.byKey(const ValueKey('map_sheet_toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(_suggestion('f_hn_1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('map_summary_card')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('map_summary_detail')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('food:f_hn_1'), findsOneWidget);
    });
  });
}
