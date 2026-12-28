import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/booking_models.dart';
import '../data/booking_repository.dart';

/// Repository đơn đặt (lưu local `tp_v1_bookings`).
final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => BookingRepository(),
);

/// Đơn đặt đã lưu local, mới nhất trước — lịch sử giao dịch Ví đọc
/// từ đây (giao diện đặt chỗ đã gỡ).
final bookingsProvider = FutureProvider<List<BookingRecord>>(
  (ref) => ref.watch(bookingRepositoryProvider).listBookings(),
);
