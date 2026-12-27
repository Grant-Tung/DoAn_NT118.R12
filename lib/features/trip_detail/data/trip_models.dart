/// Nhóm model `Trip`, `TripDto`, `TripMember`, `Activity`, `Expense`,
/// `Settlement`, `WalletData`, `TripMemory`, `PublicNote`.
class TripActivity {
  const TripActivity({
    required this.id,
    required this.dayIndex,
    required this.time,
    required this.title,
    required this.category,
    required this.costVnd,
    this.distanceKm = 1.2,
    this.note,
  });

  final String id;
  final int dayIndex; // 1-based
  final String time;
  final String title;
  final String category; // Nhà hàng, Tham quan, Khách sạn, Di chuyển
  final int costVnd;
  final double distanceKm;
  final String? note;

  factory TripActivity.fromJson(Map<String, dynamic> json) => TripActivity(
    id: json['id'] as String? ?? '',
    dayIndex: (json['dayIndex'] as num?)?.toInt() ?? 1,
    time: json['time'] as String? ?? '09:00',
    title: json['title'] as String? ?? '',
    category: json['category'] as String? ?? 'Tham quan',
    costVnd: (json['costVnd'] as num?)?.toInt() ?? 0,
    distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 1.2,
    note: json['note'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'dayIndex': dayIndex,
    'time': time,
    'title': title,
    'category': category,
    'costVnd': costVnd,
    'distanceKm': distanceKm,
    'note': note,
  };
}

class TripExpense {
  const TripExpense({
    required this.id,
    required this.title,
    required this.category,
    required this.amountVnd,
    required this.paidBy,
    required this.dateLabel,
    required this.splitWith,
    this.expenseDate,
    this.splitUserIds = const [],
  });

  final String id;
  final String title;
  final String category;
  final int amountVnd;
  final String paidBy;
  final String dateLabel;
  final List<String> splitWith;
  final DateTime? expenseDate;
  final List<String> splitUserIds;

  factory TripExpense.fromJson(Map<String, dynamic> json) =>
      TripExpense(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        category: json['category'] as String? ?? 'Khác',
        amountVnd: (json['amountVnd'] as num?)?.toInt() ?? 0,
        paidBy: json['paidBy'] as String? ?? 'Bạn',
        dateLabel: json['dateLabel'] as String? ?? 'Hôm nay',
        splitWith: (json['splitWith'] as List? ?? const [])
            .map((e) => e.toString()).toList(),
        expenseDate: DateTime.tryParse(
          json['expenseDate'] as String? ?? '',
        ),
        splitUserIds: (json['splitUserIds'] as List? ?? const [])
            .map((e) => e.toString()).toList(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'amountVnd': amountVnd,
    'paidBy': paidBy,
    'dateLabel': dateLabel,
    'splitWith': splitWith,
    'expenseDate': expenseDate?.toIso8601String(),
    'splitUserIds': splitUserIds,
  };
}

class TripMember {
  const TripMember({
    required this.id,
    required this.name,
    required this.role, // owner, editor, viewer
    this.avatar = '',
  });

  final String id;
  final String name;
  final String role;

  /// Ảnh avatar thành viên (asset local hoặc URL). Rỗng = dùng chữ cái.
  final String avatar;

  factory TripMember.fromJson(Map<String, dynamic> json) => TripMember(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'editor',
    avatar: json['avatar'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role,
    'avatar': avatar,
  };
}

class TripNote {
  const TripNote({
    required this.id,
    required this.text,
    this.isTodo = false,
    this.done = false,
  });

  final String id;
  final String text;
  final bool isTodo;
  final bool done;

  factory TripNote.fromJson(Map<String, dynamic> json) => TripNote(
    id: json['id'] as String? ?? '',
    text: json['text'] as String? ?? '',
    isTodo: json['isTodo'] as bool? ?? false,
    done: json['done'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'isTodo': isTodo,
    'done': done,
  };

  TripNote copyWith({bool? done}) =>
      TripNote(id: id, text: text, isTodo: isTodo, done: done ?? this.done);
}

class SettlementItem {
  const SettlementItem({
    required this.from,
    required this.to,
    required this.amountVnd,
    required this.tripTitle,
  });

  final String from;
  final String to;
  final int amountVnd;
  final String tripTitle;

  factory SettlementItem.fromJson(Map<String, dynamic> json) => SettlementItem(
    from: json['from'] as String? ?? '',
    to: json['to'] as String? ?? '',
    amountVnd: (json['amountVnd'] as num?)?.toInt() ?? 0,
    tripTitle: json['tripTitle'] as String? ?? '',
  );
}

class WalletSummary {
  const WalletSummary({
    required this.stars,
    required this.aiCredits,
    required this.isPro,
    required this.totalExpenseVnd,
    required this.settlements,
  });

  final int stars;
  final int aiCredits;
  final bool isPro;
  final int totalExpenseVnd;
  final List<SettlementItem> settlements;

  factory WalletSummary.fromJson(Map<String, dynamic> json) => WalletSummary(
    stars: (json['stars'] as num?)?.toInt() ?? 0,
    aiCredits: (json['aiCredits'] as num?)?.toInt() ?? 500,
    isPro: json['isPro'] as bool? ?? false,
    totalExpenseVnd: (json['totalExpenseVnd'] as num?)?.toInt() ?? 0,
    settlements: (json['settlements'] as List<dynamic>? ?? const [])
        .map((e) => SettlementItem.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class Trip {
  const Trip({
    required this.id,
    required this.title,
    required this.dateRangeLabel,
    required this.destinations,
    required this.dayCount,
    required this.budgetLimitVnd,
    required this.inviteCode,
    required this.activities,
    required this.expenses,
    required this.members,
    required this.notes,
    required this.memoryLabels,
    this.coverImage = '',
    this.galleryImages = const [],
    this.startDate,
    this.endDate,
  });

  final String id;
  final String title;
  final String dateRangeLabel;
  final List<String> destinations;
  final int dayCount;
  final int budgetLimitVnd;
  final String inviteCode;
  final List<TripActivity> activities;
  final List<TripExpense> expenses;
  final List<TripMember> members;
  final List<TripNote> notes;
  final List<String> memoryLabels;

  /// Ảnh bìa chuyến đi (asset local hoặc URL). Rỗng = UI dùng ảnh mặc định.
  final String coverImage;

  /// Ảnh gallery kỷ niệm. Rỗng = UI dùng ảnh mặc định theo điểm đến.
  final List<String> galleryImages;
  final DateTime? startDate;
  final DateTime? endDate;

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    dateRangeLabel: json['dateRangeLabel'] as String? ?? '',
    destinations: (json['destinations'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    dayCount: (json['dayCount'] as num?)?.toInt() ?? 1,
    budgetLimitVnd: (json['budgetLimitVnd'] as num?)?.toInt() ?? 0,
    inviteCode: json['inviteCode'] as String? ?? '',
    activities: (json['activities'] as List<dynamic>? ?? const [])
        .map((e) => TripActivity.fromJson(e as Map<String, dynamic>))
        .toList(),
    expenses: (json['expenses'] as List<dynamic>? ?? const [])
        .map((e) => TripExpense.fromJson(e as Map<String, dynamic>))
        .toList(),
    members: (json['members'] as List<dynamic>? ?? const [])
        .map((e) => TripMember.fromJson(e as Map<String, dynamic>))
        .toList(),
    notes: (json['notes'] as List<dynamic>? ?? const [])
        .map((e) => TripNote.fromJson(e as Map<String, dynamic>))
        .toList(),
    memoryLabels: (json['memoryLabels'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    coverImage: json['coverImage'] as String? ?? '',
    galleryImages: (json['galleryImages'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    startDate: _tryParseDate(json['startDate']),
    endDate: _tryParseDate(json['endDate']),
  );

  static DateTime? _tryParseDate(dynamic raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  int get totalExpenseVnd =>
      expenses.fold<int>(0, (sum, e) => sum + e.amountVnd);

  int get perPersonVnd => members.isEmpty
      ? totalExpenseVnd
      : (totalExpenseVnd / members.length).round();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'dateRangeLabel': dateRangeLabel,
    'destinations': destinations,
    'dayCount': dayCount,
    'budgetLimitVnd': budgetLimitVnd,
    'inviteCode': inviteCode,
    'activities': activities.map((a) => a.toJson()).toList(),
    'expenses': expenses.map((e) => e.toJson()).toList(),
    'members': members.map((m) => m.toJson()).toList(),
    'notes': notes.map((n) => n.toJson()).toList(),
    'memoryLabels': memoryLabels,
    'coverImage': coverImage,
    'galleryImages': galleryImages,
    'startDate': startDate?.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
  };

  Trip copyWith({
    String? id,
    String? title,
    String? dateRangeLabel,
    List<String>? destinations,
    int? dayCount,
    int? budgetLimitVnd,
    String? inviteCode,
    List<TripActivity>? activities,
    List<TripExpense>? expenses,
    List<TripMember>? members,
    List<TripNote>? notes,
    List<String>? memoryLabels,
    String? coverImage,
    List<String>? galleryImages,
    DateTime? startDate,
    DateTime? endDate,
  }) => Trip(
    id: id ?? this.id,
    title: title ?? this.title,
    dateRangeLabel: dateRangeLabel ?? this.dateRangeLabel,
    destinations: destinations ?? this.destinations,
    dayCount: dayCount ?? this.dayCount,
    budgetLimitVnd: budgetLimitVnd ?? this.budgetLimitVnd,
    inviteCode: inviteCode ?? this.inviteCode,
    activities: activities ?? this.activities,
    expenses: expenses ?? this.expenses,
    members: members ?? this.members,
    notes: notes ?? this.notes,
    memoryLabels: memoryLabels ?? this.memoryLabels,
    coverImage: coverImage ?? this.coverImage,
    galleryImages: galleryImages ?? this.galleryImages,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Chọn chuyến đi đang diễn ra hoặc sắp tới gần ngày [now] nhất;
/// nếu chỉ còn chuyến đi đã qua thì lấy chuyến kết thúc gần nhất.
Trip? pickNearestUpcomingOrActiveTrip(List<Trip> trips, {DateTime? now}) {
  if (trips.isEmpty) return null;
  final today = _dateOnly(now ?? DateTime.now());

  int rankFor(Trip t) {
    final s = t.startDate != null ? _dateOnly(t.startDate!) : null;
    if (s == null) return 3;
    final e = t.endDate != null
        ? _dateOnly(t.endDate!)
        : s.add(Duration(days: t.dayCount > 0 ? t.dayCount - 1 : 0));
    if (!today.isBefore(s) && !today.isAfter(e)) return 0; // đang diễn ra
    if (s.isAfter(today)) return 1; // sắp tới
    return 2; // đã qua
  }

  int distDays(Trip t) {
    final s = t.startDate != null ? _dateOnly(t.startDate!) : null;
    if (s == null) return 1 << 20;
    final e = t.endDate != null
        ? _dateOnly(t.endDate!)
        : s.add(Duration(days: t.dayCount > 0 ? t.dayCount - 1 : 0));
    if (!today.isBefore(s) && !today.isAfter(e)) {
      return today.difference(s).inDays;
    }
    if (s.isAfter(today)) return s.difference(today).inDays;
    return today.difference(e).inDays;
  }

  var best = trips.first;
  var bestRank = rankFor(best);
  var bestDist = distDays(best);
  for (final t in trips.skip(1)) {
    final r = rankFor(t);
    final d = distDays(t);
    if (r < bestRank || (r == bestRank && d < bestDist)) {
      best = t;
      bestRank = r;
      bestDist = d;
    }
  }
  return best;
}

String formatTripDateRange(DateTime? start, DateTime? end, int dayCount) {
  if (start == null) return '$dayCount ngày · Dự kiến';
  final e = end ?? start;
  String ddMm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
  if (start.year == e.year && start.month == e.month && start.day == e.day) {
    return '${ddMm(start)}.${e.year}';
  }
  return '${ddMm(start)} → ${ddMm(e)}.${e.year}';
}

String formatVndShort(int vnd) {
  if (vnd >= 1000000) {
    final tr = vnd / 1000000;
    return '${tr.toStringAsFixed(tr == tr.roundToDouble() ? 0 : 2).replaceAll('.', ',')} Tr đ';
  }
  if (vnd >= 1000) {
    return '${(vnd / 1000).round()} N đ';
  }
  return '$vnd đ';
}

/// Tổng tiền dạng "triệu" cho thẻ chuyến đi: từ 1 triệu trở lên hiện
/// 2 số thập phân, bỏ số 0 thừa ở cuối (9868104 → '9,87 triệu',
/// 5000000 → '5 triệu', 4200000 → '4,2 triệu'); dưới 1 triệu dùng
/// [formatVndShort] như cũ.
String formatVndTrieu(int vnd) {
  if (vnd < 1000000) return formatVndShort(vnd);
  var text = (vnd / 1000000).toStringAsFixed(2);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
  }
  return '${text.replaceAll('.', ',')} triệu';
}

/// Giá item chính xác, không làm tròn: nhóm 3 chữ số bằng dấu chấm +
/// 'đ' (119802 → '119.802đ', 1000 → '1.000đ', 500 → '500đ', 0 → '0đ').
///
/// Chỉ dùng cho GIÁ ITEM (marketplace,...); tổng tiền / ngân sách /
/// giỏ hàng vẫn dùng [formatVndShort] cho gọn.
String formatVndExact(int vnd) {
  final digits = vnd.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${vnd < 0 ? '-' : ''}$bufđ';
}

/// Lời mời vào trip — khớp TripInvitationOut.
class TripInvitation {
  const TripInvitation({
    required this.id,
    required this.tripId,
    this.tripTitle = '',
    this.inviterId = '',
    this.inviteeId = '',
    this.status = 'pending',
  });

  factory TripInvitation.fromJson(Map<String, dynamic> json) =>
      TripInvitation(
        id: (json['id'] as Object?)?.toString() ?? '',
        tripId: (json['tripId'] as Object?)?.toString() ?? '',
        tripTitle: (json['tripTitle'] as String?) ?? '',
        inviterId: (json['inviterId'] as Object?)?.toString() ?? '',
        inviteeId: (json['inviteeId'] as Object?)?.toString() ?? '',
        status: (json['status'] as String?) ?? 'pending',
      );

  final String id;
  final String tripId;
  final String tripTitle;
  final String inviterId;
  final String inviteeId;
  final String status;
}

/// Yêu cầu xin vào trip — khớp TripAccessRequestOut.
class TripAccessRequest {
  const TripAccessRequest({
    required this.id,
    required this.tripId,
    this.tripTitle = '',
    this.requesterId = '',
    this.message,
    this.status = 'pending',
  });

  factory TripAccessRequest.fromJson(Map<String, dynamic> json) =>
      TripAccessRequest(
        id: (json['id'] as Object?)?.toString() ?? '',
        tripId: (json['tripId'] as Object?)?.toString() ?? '',
        tripTitle: (json['tripTitle'] as String?) ?? '',
        requesterId: (json['requesterId'] as Object?)?.toString() ?? '',
        message: json['message'] as String?,
        status: (json['status'] as String?) ?? 'pending',
      );

  final String id;
  final String tripId;
  final String tripTitle;
  final String requesterId;
  final String? message;
  final String status;
}
