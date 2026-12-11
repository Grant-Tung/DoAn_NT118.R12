import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/booking_models.dart';
import '../data/booking_repository.dart';

/// Repository đơn đặt (lưu local `tp_v1_bookings`).
final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => BookingRepository(),
);

/// Danh sách đơn đặt của tôi, mới nhất trước. Tạo đơn xong sheet xác
/// nhận `invalidate` provider này để màn "Đơn đặt của tôi" thấy đơn mới.
final bookingsProvider = FutureProvider<List<BookingRecord>>(
  (ref) => ref.watch(bookingRepositoryProvider).listBookings(),
);
