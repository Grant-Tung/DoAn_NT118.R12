import 'dart:math';

import '../../../core/storage/local_demo_store.dart';
import 'booking_models.dart';

/// Lưu/đọc đơn đặt ngay trên máy qua [LocalDemoStore]
/// (key `tp_v1_bookings`, JSON thật trong SharedPreferences).
///
/// Demo chạy hoàn toàn offline: tạo đơn là ghi local + sinh mã đơn duy
/// nhất dạng `TP-EVT/HTL/TUR/ORD-...`, trạng thái "Đã xác nhận".
class BookingRepository {
  BookingRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  static int _codeCounter = 0;

  /// Mọi đơn đã đặt, mới nhất trước (theo thời điểm tạo, id làm mốc phụ
  /// khi hai đơn tạo trong cùng một mili-giây).
  Future<List<BookingRecord>> listBookings() async {
    final raw = await _store.readList(LocalDemoStore.bookingsKey);
    final records = raw.map(BookingRecord.fromJson).toList()
      ..sort((a, b) {
        final byCreated = b.createdAt.compareTo(a.createdAt);
        return byCreated != 0 ? byCreated : b.id.compareTo(a.id);
      });
    return records;
  }

  /// Tạo đơn từ [draft] với [date] + [quantity] người dùng chọn ở sheet
  /// xác nhận, lưu local rồi trả bản ghi đã lưu.
  ///
  /// Đơn hàng ([BookingKind.order]) cố định số lượng 1: tổng tiền lấy từ
  /// các dòng giỏ hàng, không nhân thêm. Các loại còn lại kẹp số lượng
  /// trong 1..20 đúng giới hạn stepper của sheet.
  Future<BookingRecord> createBooking({
    required BookingDraft draft,
    required DateTime date,
    int quantity = 1,
  }) async {
    final effectiveQuantity = draft.kind == BookingKind.order
        ? 1
        : (quantity < 1 ? 1 : (quantity > 20 ? 20 : quantity));
    final existing = await listBookings();
    final record = BookingRecord(
      id: LocalDemoStore.newUserId(),
      code: _newCode(draft.kind, {for (final e in existing) e.code}),
      kind: draft.kind,
      itemId: draft.itemId,
      title: draft.title,
      city: draft.city,
      image: draft.image,
      date: date,
      quantity: effectiveQuantity,
      unitPriceVnd: draft.unitPriceVnd,
      totalVnd: draft.totalForQuantity(effectiveQuantity),
      status: 'Đã xác nhận',
      createdAt: DateTime.now(),
      partnerName: draft.partnerName,
      note: draft.note,
      lines: draft.lines,
    );
    await _store.upsert(LocalDemoStore.bookingsKey, record.toJson());
    return record;
  }

  /// Mã đơn duy nhất: tiền tố theo loại + mốc thời gian base36 + số đếm
  /// tăng dần + phần ngẫu nhiên, kiểm tra không trùng đơn đã có.
  String _newCode(BookingKind kind, Set<String> existingCodes) {
    final random = Random();
    String code;
    do {
      _codeCounter++;
      final stamp = DateTime.now().millisecondsSinceEpoch
          .toRadixString(36)
          .toUpperCase();
      final stampPart = stamp.length > 4
          ? stamp.substring(stamp.length - 4)
          : stamp.padLeft(4, '0');
      final counterPart = _codeCounter
          .toRadixString(36)
          .toUpperCase()
          .padLeft(2, '0');
      final randomPart = random
          .nextInt(36 * 36)
          .toRadixString(36)
          .toUpperCase()
          .padLeft(2, '0');
      code = 'TP-${kind.codePrefix}-$stampPart$counterPart$randomPart';
    } while (existingCodes.contains(code));
    return code;
  }
}
