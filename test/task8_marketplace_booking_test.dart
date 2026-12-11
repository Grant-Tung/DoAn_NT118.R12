import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_chat_screen.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_screen.dart';

/// Task 8 — Marketplace:
/// - Lọc kết hợp thành phố (Tất cả/Hà Nội/Huế/Đà Lạt/Khác) × loại
///   (Tất cả/Khách sạn/Hoạt động); combo rỗng có nút 'Xóa bộ lọc'.
/// - Thẻ item: Chat người bán mở hội thoại thật + gửi được tin,
///   thêm vào giỏ tăng badge, Đặt chỗ qua BookingConfirmSheet.
/// - Đặt khách sạn ra mã TP-HTL + QR; thanh toán giỏ ra TP-ORD + QR
///   và xóa giỏ; đơn lưu local `tp_v1_bookings`.
/// - Không tràn ở 320×700.
///
/// Lưu ý timer: mock repository delay 120ms (bookings/conversations),
/// FadeSlideIn 350ms, toast tự tắt sau 2s — các helper pump đủ lâu
/// thay vì pumpAndSettle (toast/sheet animation dễ treo settle).

Future<SharedPreferences> _pumpMarketplace(
  WidgetTester tester, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/marketplace',
    routes: [
      GoRoute(
        path: '/marketplace',
        builder: (_, _) => const MarketplaceScreen(),
      ),
      GoRoute(
        path: '/marketplace/chat',
        builder: (_, _) => const MarketplaceChatListScreen(),
      ),
      GoRoute(
        path: '/bookings',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('bookings-stub'))),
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
  await _pumpFrames(tester);
  return prefs;
}

/// Pump vài frame dài để mock delay (120ms) + FadeSlideIn (350ms)
/// chạy xong, không phụ thuộc pumpAndSettle.
Future<void> _pumpFrames(WidgetTester tester, [int times = 6]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // Chip lọc ở đầu ListView có thể đã bị tháo khỏi cây khi danh sách
    // cuộn xuống; kéo về đầu rồi mới chạm.
    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _cityChip(String city) => find.byKey(ValueKey('marketplace_city_$city'));
Finder _typeChip(String type) => find.byKey(ValueKey('marketplace_type_$type'));

/// Bấm nút xác nhận trong BookingConfirmSheet (key của booking core)
/// rồi chờ sheet đóng + màn thành công (QR) mở.
Future<void> _confirmBooking(WidgetTester tester) async {
  final confirm = find.byKey(const ValueKey('booking_confirm_button'));
  expect(confirm, findsOneWidget);
  await tester.ensureVisible(confirm);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(confirm);
  await _pumpFrames(tester, 5);
}

void main() {
  group('Task 8 — Marketplace lọc + giỏ + chat + đặt chỗ', () {
    testWidgets('lọc Huế + Khách sạn chỉ còn khách sạn Huế; combo rỗng '
        'Khác + Khách sạn có nút Xóa bộ lọc', (tester) async {
      await _pumpMarketplace(tester);

      // Mọi chip thành phố/loại đều hiện.
      for (final city in ['Tất cả', 'Hà Nội', 'Huế', 'Đà Lạt', 'Khác']) {
        expect(_cityChip(city), findsOneWidget, reason: 'chip $city');
      }
      for (final type in ['Tất cả', 'Khách sạn', 'Hoạt động']) {
        expect(_typeChip(type), findsOneWidget, reason: 'chip $type');
      }

      await _tap(tester, _cityChip('Huế'));
      await _tap(tester, _typeChip('Khách sạn'));
      await _pumpFrames(tester, 3);

      expect(find.text('Meliá Vinpearl Hue — Phòng Deluxe'), findsWidgets);
      expect(
        find.text('Khách sạn ven sông Hương — Phòng view sông'),
        findsWidgets,
      );
      // Tour Huế và khách sạn thành phố khác bị lọc mất.
      expect(find.text('Du thuyền Sông Hương & Ca Huế tối'), findsNothing);
      expect(find.text('Homestay Nhà Thông Xanh'), findsNothing);
      expect(
        find.text('Khách sạn phố cổ Hoàn Kiếm — Phòng Superior'),
        findsNothing,
      );

      // Khác (Quảng Ninh/Hội An) chỉ có tour: Khác + Khách sạn = rỗng.
      await _tap(tester, _cityChip('Khác'));
      await _pumpFrames(tester, 3);
      expect(find.text('Xóa bộ lọc'), findsOneWidget);

      await _tap(tester, find.text('Xóa bộ lọc'));
      await _pumpFrames(tester, 3);
      expect(find.text('Meliá Vinpearl Hue — Phòng Deluxe'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('thêm vào giỏ tăng badge + toast xác nhận', (tester) async {
      await _pumpMarketplace(tester);
      expect(find.text('1'), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('add_to_cart_mk_1')));
      expect(find.text('Đã thêm vào giỏ hàng'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      // Toast tự tắt sau 2s — pump qua để không còn timer pending.
      await tester.pump(const Duration(seconds: 2, milliseconds: 200));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Chat người bán mở hội thoại, có tin chào và gửi được tin', (
      tester,
    ) async {
      await _pumpMarketplace(tester);

      await _tap(tester, find.byKey(const ValueKey('chat_seller_mk_1')));
      await _pumpFrames(tester, 3);

      expect(find.byType(MarketplaceChatDetailScreen), findsOneWidget);
      // Tiêu đề + tin chào nhắc đối tác/sản phẩm, không lộ ghi chú backend.
      expect(find.text('Meliá Partner'), findsWidgets);
      expect(find.textContaining('tư vấn về'), findsOneWidget);
      expect(find.textContaining('backend'), findsNothing);

      await tester.enterText(
        find.byType(TextField),
        'Phòng Deluxe cuối tuần này còn trống không ạ?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('marketplace_chat_send')));
      await _pumpFrames(tester, 3);

      expect(
        find.text('Phòng Deluxe cuối tuần này còn trống không ạ?'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('đặt khách sạn qua sheet ra mã TP-HTL + QR, lưu local', (
      tester,
    ) async {
      final prefs = await _pumpMarketplace(tester);

      await _tap(tester, _cityChip('Huế'));
      await _tap(tester, _typeChip('Khách sạn'));
      await _tap(tester, find.byKey(const ValueKey('book_mk_1')));
      await _pumpFrames(tester, 3);

      // Sheet đặt phòng: nhãn ngày/số phòng đúng cho khách sạn.
      expect(find.text('Ngày nhận phòng'), findsOneWidget);
      expect(find.text('Số phòng'), findsOneWidget);

      await _confirmBooking(tester);

      expect(find.textContaining('TP-HTL'), findsWidgets);
      expect(find.byType(QrImageView), findsOneWidget);
      final saved = prefs.getString(LocalDemoStore.bookingsKey) ?? '';
      expect(saved, contains('TP-HTL'));
      expect(saved, contains('mk_1'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('thanh toán giỏ ra mã TP-ORD + QR và xóa giỏ', (tester) async {
      final prefs = await _pumpMarketplace(tester);

      await _tap(tester, find.byKey(const ValueKey('add_to_cart_mk_1')));
      await tester.pump(const Duration(seconds: 2, milliseconds: 200));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);

      // Mở giỏ từ AppBar rồi thanh toán.
      await _tap(tester, find.byTooltip('Giỏ hàng'));
      await _pumpFrames(tester, 3);
      expect(find.text('Giỏ hàng'), findsOneWidget);
      await _tap(tester, find.textContaining('Thanh toán'));
      await _pumpFrames(tester, 3);

      // BookingConfirmSheet kind order với dòng chi tiết giỏ.
      expect(find.text('Đơn hàng Marketplace'), findsWidgets);
      await _confirmBooking(tester);

      expect(find.textContaining('TP-ORD'), findsWidgets);
      expect(find.byType(QrImageView), findsOneWidget);
      final saved = prefs.getString(LocalDemoStore.bookingsKey) ?? '';
      expect(saved, contains('TP-ORD'));

      // Quay lại Marketplace: giỏ đã xóa nên badge biến mất.
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Hoàn tất'));
      await _pumpFrames(tester, 4);
      expect(find.text('Marketplace'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('không tràn ở 320×700 khi cuộn hết danh sách', (tester) async {
      await _pumpMarketplace(tester, size: const Size(320, 700));
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 14; i++) {
        await tester.drag(scrollable, const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.takeException(),
          isNull,
          reason: 'tràn layout sau lần cuộn ${i + 1}',
        );
      }
      // Cuộn tới mục đơn đặt ở cuối danh sách.
      expect(find.text('Đơn đặt của tôi'), findsWidgets);
      expect(find.text('Xem tất cả'), findsWidgets);
    });
  });
}
