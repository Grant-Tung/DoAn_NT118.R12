import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/booking/data/booking_models.dart';
import 'package:travelplanner/features/booking/data/booking_repository.dart';
import 'package:travelplanner/features/booking/presentation/booking_confirm_sheet.dart';
import 'package:travelplanner/features/booking/presentation/booking_success_screen.dart';
import 'package:travelplanner/features/booking/presentation/my_bookings_screen.dart';

/// Task 8 (lõi booking) — đặt chỗ/thanh toán dùng chung:
/// - Repository lưu JSON thật vào `tp_v1_bookings`, mã đơn đúng tiền tố
///   TP-EVT/HTL/TUR/ORD, duy nhất, đọc lại mới nhất trước.
/// - Sheet xác nhận: mặc định số lượng 1 + ngày mai, stepper nhân tổng
///   tiền, xác nhận khách sạn ra màn thành công có QR + mã TP-HTL.
/// - Đơn hàng cố định số lượng 1 (không stepper), tổng từ các dòng.
/// - "Đơn đặt của tôi" hiện đơn, chạm mở chi tiết QR; trống có hành
///   động về Marketplace; không tràn ở 320×700 (kể cả dark mode).

BookingDraft _hotelDraft() => const BookingDraft(
  kind: BookingKind.hotel,
  itemId: 'hotel_hue_1',
  title: 'Khách sạn Sông Hương',
  unitPriceVnd: 850000,
  city: 'Huế',
  quantityLabel: 'Số phòng',
  dateLabel: 'Ngày nhận phòng',
  unitLabel: 'phòng',
  partnerName: 'Song Huong Hotel',
);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'repository: 4 loại đúng prefix, lưu/đọc lại từ tp_v1_bookings',
    () async {
      final repo = BookingRepository();
      final date = DateTime(2026, 12, 20);

      final event = await repo.createBooking(
        draft: const BookingDraft(
          kind: BookingKind.event,
          itemId: 'ev_1',
          title: 'Lễ hội Ánh sáng',
          unitPriceVnd: 200000,
        ),
        date: date,
        quantity: 2,
      );
      final hotel = await repo.createBooking(
        draft: _hotelDraft(),
        date: date,
        quantity: 3,
      );
      final tour = await repo.createBooking(
        draft: const BookingDraft(
          kind: BookingKind.tour,
          itemId: 'tour_1',
          title: 'Tour Đại Nội',
          unitPriceVnd: 450000,
          unitLabel: 'khách',
        ),
        date: date,
      );
      final order = await repo.createBooking(
        draft: const BookingDraft(
          kind: BookingKind.order,
          itemId: 'cart_1',
          title: 'Đơn Marketplace',
          unitPriceVnd: 999000,
          unitLabel: 'đơn',
          lines: [
            BookingLine(
              itemId: 'p_1',
              title: 'Mũ cói',
              quantity: 2,
              unitPriceVnd: 120000,
            ),
            BookingLine(
              itemId: 'p_2',
              title: 'Khăn lụa',
              quantity: 1,
              unitPriceVnd: 300000,
            ),
          ],
        ),
        date: date,
        // Đơn hàng cố định số lượng 1 dù truyền vào lớn hơn.
        quantity: 5,
      );

      expect(event.code, startsWith('TP-EVT-'));
      expect(hotel.code, startsWith('TP-HTL-'));
      expect(tour.code, startsWith('TP-TUR-'));
      expect(order.code, startsWith('TP-ORD-'));
      final codes = {event.code, hotel.code, tour.code, order.code};
      expect(codes, hasLength(4), reason: 'mã đơn phải duy nhất');

      for (final record in [event, hotel, tour, order]) {
        expect(record.id, startsWith('usr_'));
        expect(record.status, 'Đã xác nhận');
      }
      expect(event.totalVnd, 400000);
      expect(hotel.totalVnd, 2550000);
      expect(order.quantity, 1);
      expect(order.totalVnd, 540000, reason: 'tổng từ các dòng giỏ hàng');
      expect(order.kindLabel, 'Đơn hàng');

      // JSON thật trong SharedPreferences dưới đúng key.
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(LocalDemoStore.bookingsKey);
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as List;
      expect(decoded, hasLength(4));

      // Đọc lại: mới nhất trước, đủ field qua vòng JSON.
      final listed = await BookingRepository().listBookings();
      expect(listed.map((r) => r.code), [
        order.code,
        tour.code,
        hotel.code,
        event.code,
      ]);
      expect(listed.first.lines, hasLength(2));
      expect(listed.first.lines.first.totalVnd, 240000);
      expect(listed[2].partnerName, 'Song Huong Hotel');
      expect(listed[2].date, date);
    },
  );

  test('fromJson chịu field thiếu/sai kiểu, không throw', () {
    final empty = BookingRecord.fromJson({});
    expect(empty.status, 'Đã xác nhận');
    expect(empty.quantity, 1);
    expect(empty.totalVnd, 0);
    expect(empty.lines, isEmpty);

    final partial = BookingRecord.fromJson({
      'kind': 'hotel',
      'quantity': '2',
      'unitPriceVnd': 500000,
      'date': 'không-phải-ngày',
      'lines': 'hỏng',
    });
    expect(partial.kind, BookingKind.hotel);
    expect(partial.quantity, 2);
    expect(partial.totalVnd, 1000000, reason: 'thiếu tổng thì tự tính');
  });

  testWidgets(
    'sheet khách sạn: mặc định 1 phòng + ngày mai, xác nhận ra success '
    'có QR + mã TP-HTL và đã lưu tp_v1_bookings',
    (tester) async {
      BookingRecord? result;
      BookingRecord? created;
      var finished = false;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () async {
                      result = await showBookingConfirmSheet(
                        context,
                        _hotelDraft(),
                        onCreated: (record) => created = record,
                      );
                      finished = true;
                    },
                    child: const Text('Đặt phòng'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Đặt phòng'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final tomorrow = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 1));
      expect(find.byType(BookingConfirmSheet), findsOneWidget);
      expect(find.text('Khách sạn Sông Hương'), findsOneWidget);
      expect(find.textContaining('Huế'), findsOneWidget);
      expect(find.text(formatBookingDate(tomorrow)), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('booking_quantity_value')))
            .data,
        '1 phòng',
      );
      expect(find.text('850.000đ'), findsWidgets);

      // Stepper tăng số phòng thì tổng tiền nhân theo.
      await tester.tap(find.byKey(const ValueKey('booking_quantity_plus')));
      await tester.pump();
      expect(find.text('2 phòng'), findsOneWidget);
      expect(find.text('1.700.000đ'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('booking_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byType(BookingSuccessScreen), findsOneWidget);
      expect(find.text('Đặt chỗ thành công'), findsOneWidget);
      final codeText = tester
          .widget<Text>(find.byKey(const ValueKey('booking_code')))
          .data!;
      expect(codeText, startsWith('TP-HTL-'));
      expect(find.byKey(const ValueKey('booking_success_qr')), findsOneWidget);
      final qrData = tester
          .widget<BookingSuccessScreen>(find.byType(BookingSuccessScreen))
          .qrData;
      expect(qrData, contains(codeText));
      expect(qrData, contains('Khách sạn Sông Hương'));
      expect(created?.code, codeText);
      expect(finished, isFalse, reason: 'chưa đóng màn thành công');

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(LocalDemoStore.bookingsKey);
      expect(raw, isNotNull);
      expect(raw, contains(codeText));

      // Hoàn tất đóng màn thành công, future trả bản ghi.
      await tester.ensureVisible(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(finished, isTrue);
      expect(result?.code, codeText);
      expect(result?.quantity, 2);
      expect(result?.totalVnd, 1700000);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sheet đơn hàng: không stepper, tổng từ dòng, nút thanh toán', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showBookingConfirmSheet(
                    context,
                    const BookingDraft(
                      kind: BookingKind.order,
                      itemId: 'cart_9',
                      title: 'Đơn Marketplace',
                      unitPriceVnd: 540000,
                      unitLabel: 'đơn',
                      lines: [
                        BookingLine(
                          itemId: 'p_1',
                          title: 'Mũ cói',
                          quantity: 2,
                          unitPriceVnd: 120000,
                        ),
                        BookingLine(
                          itemId: 'p_2',
                          title: 'Khăn lụa',
                          quantity: 1,
                          unitPriceVnd: 300000,
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Thanh toán'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Thanh toán'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('booking_quantity_plus')), findsNothing);
    expect(find.byKey(const ValueKey('booking_quantity_minus')), findsNothing);
    expect(find.text('Mũ cói × 2'), findsOneWidget);
    expect(find.text('Khăn lụa × 1'), findsOneWidget);
    expect(find.text('540.000đ'), findsOneWidget);
    expect(find.text('Xác nhận thanh toán'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('booking_confirm_button')));
    await tester.pumpAndSettle();
    expect(find.text('Thanh toán thành công'), findsOneWidget);
    final codeText = tester
        .widget<Text>(find.byKey(const ValueKey('booking_code')))
        .data!;
    expect(codeText, startsWith('TP-ORD-'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('MyBookings hiện đơn mới nhất trước, chạm mở chi tiết QR', (
    tester,
  ) async {
    final repo = BookingRepository();
    final hotel = await repo.createBooking(
      draft: _hotelDraft(),
      date: DateTime(2026, 12, 20),
    );
    final tour = await repo.createBooking(
      draft: const BookingDraft(
        kind: BookingKind.tour,
        itemId: 'tour_1',
        title: 'Tour Đại Nội',
        unitPriceVnd: 450000,
        city: 'Huế',
        unitLabel: 'khách',
      ),
      date: DateTime(2026, 12, 21),
      quantity: 2,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MyBookingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Đơn đặt của tôi'), findsOneWidget);
    expect(find.text('Khách sạn Sông Hương'), findsOneWidget);
    expect(find.text('Tour Đại Nội'), findsOneWidget);
    expect(find.text(hotel.code), findsOneWidget);
    expect(find.text(tour.code), findsOneWidget);
    expect(find.text('900.000đ'), findsOneWidget);
    expect(find.text('Đã xác nhận'), findsNWidgets(2));
    // Mới nhất (tour) nằm trên khách sạn.
    expect(
      tester.getTopLeft(find.text('Tour Đại Nội')).dy,
      lessThan(tester.getTopLeft(find.text('Khách sạn Sông Hương')).dy),
    );

    await tester.tap(find.text('Tour Đại Nội'));
    await tester.pumpAndSettle();
    expect(find.byType(BookingSuccessScreen), findsOneWidget);
    expect(find.text('Chi tiết đơn đặt'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('booking_code'))).data,
      tour.code,
    );
    expect(find.byKey(const ValueKey('booking_success_qr')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MyBookings trống ở 320x700: empty state về Marketplace', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 700));
    final router = GoRouter(
      initialLocation: '/bookings',
      routes: [
        GoRoute(path: '/bookings', builder: (_, _) => const MyBookingsScreen()),
        GoRoute(
          path: '/marketplace',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('marketplace-stub'))),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chưa có đơn đặt nào'), findsOneWidget);
    expect(find.text('Khám phá Marketplace'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Khám phá Marketplace'));
    await tester.pumpAndSettle();
    expect(find.text('marketplace-stub'), findsOneWidget);
  });

  testWidgets('success dark mode 320x700 cuộn được, không tràn', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 700));
    final record = await BookingRepository().createBooking(
      draft: _hotelDraft(),
      date: DateTime(2026, 12, 20),
      quantity: 2,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: BookingSuccessScreen(record: record),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Đặt chỗ thành công'), findsOneWidget);
    expect(find.byKey(const ValueKey('booking_success_qr')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Hoàn tất'));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn tất'), findsOneWidget);
    expect(find.text('Đơn đặt của tôi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet ở 320x700 không tràn, nút xác nhận chạm được', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 700));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showBookingConfirmSheet(context, _hotelDraft()),
                  child: const Text('Đặt phòng'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Đặt phòng'));
    await tester.pumpAndSettle();
    expect(find.byType(BookingConfirmSheet), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey('booking_confirm_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận đặt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
