/// Mô hình đặt chỗ / thanh toán dùng chung cho sự kiện, khách sạn, tour
/// và đơn hàng Marketplace (Task 8).
///
/// Luồng: màn chi tiết tạo [BookingDraft] → sheet xác nhận cho chọn ngày
/// + số lượng → [BookingRecord] được lưu local (`tp_v1_bookings`) và hiện
/// ở màn thành công (kèm QR) + danh sách "Đơn đặt của tôi".
library;

/// Loại đơn đặt.
enum BookingKind { event, hotel, tour, order }

extension BookingKindX on BookingKind {
  /// Nhãn tiếng Việt hiển thị trên UI.
  String get label => switch (this) {
    BookingKind.event => 'Sự kiện',
    BookingKind.hotel => 'Khách sạn',
    BookingKind.tour => 'Tour',
    BookingKind.order => 'Đơn hàng',
  };

  /// Tiền tố mã đơn: `TP-EVT-...`, `TP-HTL-...`, `TP-TUR-...`,
  /// `TP-ORD-...`.
  String get codePrefix => switch (this) {
    BookingKind.event => 'EVT',
    BookingKind.hotel => 'HTL',
    BookingKind.tour => 'TUR',
    BookingKind.order => 'ORD',
  };

  /// Đọc lại từ JSON; giá trị lạ/thiếu thì coi như đơn hàng chung.
  static BookingKind fromName(Object? raw) {
    for (final kind in BookingKind.values) {
      if (kind.name == raw) return kind;
    }
    return BookingKind.order;
  }
}

/// Một dòng trong đơn (vd: một món trong giỏ Marketplace).
class BookingLine {
  const BookingLine({
    required this.itemId,
    required this.title,
    required this.quantity,
    required this.unitPriceVnd,
    this.image = '',
  });

  final String itemId;
  final String title;
  final int quantity;
  final int unitPriceVnd;
  final String image;

  int get totalVnd => quantity * unitPriceVnd;

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'title': title,
    'quantity': quantity,
    'unitPriceVnd': unitPriceVnd,
    'image': image,
  };

  /// Chịu field thiếu/sai kiểu: thiếu thì dùng mặc định an toàn.
  factory BookingLine.fromJson(Map<String, dynamic> json) => BookingLine(
    itemId: _asString(json['itemId']),
    title: _asString(json['title']),
    quantity: _asInt(json['quantity'], fallback: 1),
    unitPriceVnd: _asInt(json['unitPriceVnd']),
    image: _asString(json['image']),
  );
}

/// Thông tin màn chi tiết truyền vào sheet xác nhận đặt chỗ.
///
/// - [unitPriceVnd]: giá một đơn vị ([unitLabel], vd "vé"/"phòng"/"khách").
/// - [lines]: dòng chi tiết (giỏ hàng); có [lines] thì tổng tiền là tổng
///   các dòng, không nhân thêm số lượng ở sheet.
/// - [defaultDate]: ngày mặc định (vd ngày diễn ra sự kiện); null thì
///   sheet tự lấy ngày mai.
class BookingDraft {
  const BookingDraft({
    required this.kind,
    required this.itemId,
    required this.title,
    required this.unitPriceVnd,
    this.city = '',
    this.image = '',
    this.defaultDate,
    this.quantityLabel = 'Số lượng',
    this.dateLabel = 'Ngày',
    this.unitLabel = 'vé',
    this.partnerName = '',
    this.note = '',
    this.lines = const <BookingLine>[],
  });

  final BookingKind kind;
  final String itemId;
  final String title;
  final int unitPriceVnd;
  final String city;
  final String image;
  final DateTime? defaultDate;
  final String quantityLabel;
  final String dateLabel;
  final String unitLabel;
  final String partnerName;
  final String note;
  final List<BookingLine> lines;

  /// Tổng tiền các dòng chi tiết (0 khi không có dòng nào).
  int get linesTotalVnd => lines.fold(0, (sum, line) => sum + line.totalVnd);

  /// Tổng tiền theo [quantity] chọn ở sheet. Có [lines] thì lấy tổng
  /// các dòng (đơn hàng cố định số lượng 1, không nhân tiền hai lần).
  int totalForQuantity(int quantity) =>
      lines.isNotEmpty ? linesTotalVnd : unitPriceVnd * quantity;
}

/// Một đơn đã đặt, lưu local dạng JSON trong `tp_v1_bookings`.
class BookingRecord {
  const BookingRecord({
    required this.id,
    required this.code,
    required this.kind,
    required this.itemId,
    required this.title,
    required this.city,
    required this.image,
    required this.date,
    required this.quantity,
    required this.unitPriceVnd,
    required this.totalVnd,
    required this.status,
    required this.createdAt,
    required this.partnerName,
    required this.note,
    required this.lines,
  });

  /// Id dữ liệu người dùng tạo, dạng `usr_...`.
  final String id;

  /// Mã đơn hiển thị + nhúng trong QR, vd `TP-HTL-8K2QX4`.
  final String code;
  final BookingKind kind;
  final String itemId;
  final String title;
  final String city;
  final String image;

  /// Ngày sử dụng dịch vụ / ngày nhận hàng người dùng đã chọn.
  final DateTime date;
  final int quantity;
  final int unitPriceVnd;
  final int totalVnd;

  /// Trạng thái hiển thị, hiện tại luôn là "Đã xác nhận".
  final String status;
  final DateTime createdAt;
  final String partnerName;
  final String note;
  final List<BookingLine> lines;

  String get kindLabel => kind.label;

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'kind': kind.name,
    'itemId': itemId,
    'title': title,
    'city': city,
    'image': image,
    'date': date.toIso8601String(),
    'quantity': quantity,
    'unitPriceVnd': unitPriceVnd,
    'totalVnd': totalVnd,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'partnerName': partnerName,
    'note': note,
    'lines': [for (final line in lines) line.toJson()],
  };

  /// Chịu field thiếu/sai kiểu (dữ liệu cũ, JSON sửa tay): thiếu tổng
  /// tiền thì tự tính từ đơn giá × số lượng hoặc tổng các dòng, thiếu
  /// ngày thì lấy thời điểm hiện tại, không bao giờ throw.
  factory BookingRecord.fromJson(Map<String, dynamic> json) {
    final quantity = _asInt(json['quantity'], fallback: 1);
    final unitPriceVnd = _asInt(json['unitPriceVnd']);
    final lines = <BookingLine>[
      if (json['lines'] is List)
        for (final item in json['lines'] as List)
          if (item is Map)
            BookingLine.fromJson(Map<String, dynamic>.from(item)),
    ];
    var totalVnd = _asInt(json['totalVnd']);
    if (totalVnd == 0) {
      totalVnd = lines.isNotEmpty
          ? lines.fold(0, (sum, line) => sum + line.totalVnd)
          : unitPriceVnd * quantity;
    }
    final createdAt = _asDate(json['createdAt']) ?? DateTime.now();
    return BookingRecord(
      id: _asString(json['id']),
      code: _asString(json['code']),
      kind: BookingKindX.fromName(json['kind']),
      itemId: _asString(json['itemId']),
      title: _asString(json['title']),
      city: _asString(json['city']),
      image: _asString(json['image']),
      date: _asDate(json['date']) ?? createdAt,
      quantity: quantity,
      unitPriceVnd: unitPriceVnd,
      totalVnd: totalVnd,
      status: _asString(json['status'], fallback: 'Đã xác nhận'),
      createdAt: createdAt,
      partnerName: _asString(json['partnerName']),
      note: _asString(json['note']),
      lines: lines,
    );
  }
}

/// Ngày dạng `dd/MM/yyyy` dùng chung cho sheet/thành công/danh sách đơn.
String formatBookingDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

String _asString(Object? raw, {String fallback = ''}) {
  final value = raw?.toString() ?? '';
  return value.isEmpty ? fallback : value;
}

int _asInt(Object? raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num) return raw.round();
  if (raw is String) return int.tryParse(raw) ?? fallback;
  return fallback;
}

DateTime? _asDate(Object? raw) {
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
  return null;
}
