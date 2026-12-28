import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/features/booking/data/booking_models.dart';
import 'package:travelplanner/features/booking/data/booking_repository.dart';

/// Lõi booking còn lại sau khi gỡ giao diện đặt chỗ (sheet xác nhận,
/// màn thành công, "Đơn đặt của tôi" đã xóa — không còn lối vào):
/// repository lưu JSON thật vào `tp_v1_bookings` (lịch sử ví vẫn đọc),
/// mã đơn đúng tiền tố TP-EVT/HTL/TUR/ORD, duy nhất, mới nhất trước.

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
}
