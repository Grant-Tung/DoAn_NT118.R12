import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/offline/offline_cache.dart';
import '../../../shared/widgets/app_images.dart';
import 'trip_models.dart';

abstract interface class TripRepository {
  Future<List<Trip>> getTrips();

  /// Chi tiết trip CÔNG KHAI theo id (`GET /public/trips/{id}`) — dùng
  /// cho màn chi tiết trip chia sẻ; trả null khi trip không tồn tại (404),
  /// throw khi lỗi khác (mất mạng, 403...). Không cần là thành viên.
  Future<Trip?> getPublicTrip(String tripId);

  /// Tạo bản sao của 1 trip công khai thành trip riêng của mình
  /// ("Dùng lịch trình này"): lấy chi tiết trip gốc rồi tạo trip mới
  /// bằng `POST /trips` với cùng điểm đến/ngày/ngân sách. Server trừ
  /// 10 sao phí mở trip (402 khi không đủ sao) — UI phải báo trước.
  Future<Trip> cloneTrip(String tripId, {String? title});

  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  });
  Future<Trip?> joinByCode(String code, String userName);
  Future<TripActivity> addActivity(String tripId, TripActivity activity);
  Future<TripExpense> addExpense(String tripId, TripExpense expense);
  Future<TripNote> addNote(String tripId, String text, {bool isTodo = false});
  Future<bool> toggleNote(String tripId, String noteId, bool currentDone);
  Future<WalletSummary> getWallet();
  Future<List<String>> generateAiTrip({
    required String destination,
    required int days,
    required String style,
  });

  // P1-6: quản lý thành viên trip.
  Future<void> inviteMember(String tripId, String userId);
  Future<List<TripInvitation>> listPendingInvitations();
  Future<void> respondInvitation(String invitationId, bool accept);
  Future<List<TripAccessRequest>> listPendingAccessRequests();
  Future<void> respondAccessRequest(String requestId, bool approve);
  Future<void> requestAccess(String tripId, String message);
  Future<void> deleteTrip(String tripId);
}

/// Body `POST /trips` để nhân bản 1 trip công khai từ chi tiết thô của
/// nó (`GET /public/trips/{id}` — cùng shape với `GET /trips/{id}`).
/// Giữ nguyên điểm đến (kèm placeId khi có), ngày, ngân sách, tiền tệ;
/// bản sao luôn `private`. Hàm thuần để test được không cần mạng.
Map<String, dynamic> buildCloneRequestBody(
  Map<String, dynamic> detail, {
  String? title,
}) {
  final origTitle = detail['title'] as String? ?? 'Chuyến đi';
  final rawDests = detail['destinations'] as List<dynamic>? ?? const [];
  final destinations = rawDests.whereType<Map<String, dynamic>>().map((
    d,
  ) {
    return {
      if (d['placeId'] is String && (d['placeId'] as String).isNotEmpty)
        'placeId': d['placeId'],
      'name': (d['name'] as String?) ?? '',
      'dayIndex': (d['dayIndex'] as num?)?.toInt() ?? 1,
      'orderIndex': (d['orderIndex'] as num?)?.toInt() ?? 0,
      if (d['startTime'] != null) 'startTime': d['startTime'],
      if (d['priceMinor'] != null) 'priceMinor': d['priceMinor'],
      if (d['note'] != null) 'note': d['note'],
    };
  }).toList();
  final newTitle = title?.trim();
  return {
    'title': (newTitle != null && newTitle.isNotEmpty)
        ? newTitle
        : 'Bản sao của $origTitle',
    'destinations': destinations,
    if (detail['startDate'] != null) 'startDate': detail['startDate'],
    if (detail['endDate'] != null) 'endDate': detail['endDate'],
    if (detail['budgetMinor'] != null) 'budgetMinor': detail['budgetMinor'],
    'currency': (detail['currency'] as String?) ?? 'VND',
    'visibility': 'private',
  };
}

class MockTripRepository implements TripRepository {
  @override
  Future<List<Trip>> getTrips() async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    return [
      Trip(
        id: 'trip_hue_2026',
        title: 'Huế 3N2D 2026',
        dateRangeLabel: '13.11 → 15.11.2026',
        startDate: DateTime(2026, 11, 13),
        endDate: DateTime(2026, 11, 15),
        destinations: const ['Huế'],
        dayCount: 3,
        budgetLimitVnd: 12000000,
        inviteCode: 'HUE2026',
        activities: [
          TripActivity(
            id: 'a1',
            dayIndex: 1,
            time: '05:30',
            title: 'Cảng hàng không Quốc tế Phú Bài',
            category: 'Di chuyển',
            costVnd: 200000,
            distanceKm: 15.0,
          ),
          TripActivity(
            id: 'a2',
            dayIndex: 1,
            time: '08:30',
            title: 'Quán Hương – Bèo Nậm Lọc',
            category: 'Nhà hàng',
            costVnd: 285000,
            distanceKm: 1.4,
          ),
          TripActivity(
            id: 'a3',
            dayIndex: 1,
            time: '09:00',
            title: 'Cung An Định',
            category: 'Tham quan',
            costVnd: 420000,
            distanceKm: 0.9,
          ),
          TripActivity(
            id: 'a4',
            dayIndex: 1,
            time: '10:00',
            title: 'Lăng vua Tự Đức',
            category: 'Tham quan',
            costVnd: 1130000,
            distanceKm: 4.5,
          ),
          TripActivity(
            id: 'a5',
            dayIndex: 1,
            time: '12:00',
            title: 'Cơm niêu Chạn',
            category: 'Nhà hàng',
            costVnd: 1090000,
            distanceKm: 2.0,
          ),
          TripActivity(
            id: 'a6',
            dayIndex: 1,
            time: '14:00',
            title: 'Meliá Vinpearl Hue',
            category: 'Khách sạn',
            costVnd: 57000,
            distanceKm: 0.6,
          ),
          TripActivity(
            id: 'a7',
            dayIndex: 1,
            time: '17:00',
            title: 'Chùa Thiên Mụ',
            category: 'Tham quan',
            costVnd: 564000,
            distanceKm: 4.2,
          ),
          TripActivity(
            id: 'a8',
            dayIndex: 2,
            time: '08:00',
            title: 'Đại Nội Huế',
            category: 'Tham quan',
            costVnd: 800000,
            distanceKm: 1.8,
          ),
          TripActivity(
            id: 'a9',
            dayIndex: 3,
            time: '09:30',
            title: 'Chợ Đông Ba mua quà',
            category: 'Mua sắm',
            costVnd: 650000,
            distanceKm: 1.1,
          ),
        ],
        expenses: [
          TripExpense(
            id: 'e1',
            title: 'Ăn uống đặc sản Huế',
            category: 'Ăn uống',
            amountVnd: 2680000,
            paidBy: 'Kim',
            dateLabel: '13/11/2026',
            splitWith: ['Kim', 'Minh Anh', 'Linh'],
          ),
          TripExpense(
            id: 'e2',
            title: 'Thuê xe di chuyển',
            category: 'Di chuyển',
            amountVnd: 158000,
            paidBy: 'Minh Anh',
            dateLabel: '13/11/2026',
            splitWith: ['Kim', 'Minh Anh', 'Linh'],
          ),
          TripExpense(
            id: 'e3',
            title: 'Vé tham quan di tích',
            category: 'Hoạt động',
            amountVnd: 2900000,
            paidBy: 'Kim',
            dateLabel: '14/11/2026',
            splitWith: ['Kim', 'Minh Anh', 'Linh'],
          ),
          TripExpense(
            id: 'e4',
            title: 'Chi phí phát sinh & quà',
            category: 'Khác',
            amountVnd: 4130104,
            paidBy: 'Linh',
            dateLabel: '15/11/2026',
            splitWith: ['Kim', 'Minh Anh', 'Linh'],
          ),
        ],
        members: [
          TripMember(
            id: 'm1',
            name: 'Kim (Chủ trip)',
            role: 'owner',
            avatar: AppImages.woman2,
          ),
          TripMember(
            id: 'm2',
            name: 'Minh Anh',
            role: 'editor',
            avatar: AppImages.woman1,
          ),
          TripMember(id: 'm3', name: 'Linh', role: 'viewer'),
        ],
        notes: [
          TripNote(
            id: 'n1',
            text: 'Mang theo nón lá & kem chống nắng',
            isTodo: true,
            done: true,
          ),
          TripNote(
            id: 'n2',
            text: 'Đặt vé thuyền rồng sông Hương buổi tối',
            isTodo: true,
          ),
          TripNote(id: 'n3', text: 'Quán chè Hẻm mở từ 15:00'),
        ],
        memoryLabels: [
          'Cửa sổ máy bay sáng sớm',
          'Chùa Thiên Mụ hoàng hôn',
          'Bún bò Huế nóng hổi',
          'Đại Nội rực nắng',
        ],
        coverImage: AppImages.hueTemple,
        galleryImages: const [
          AppImages.hueTemple,
          AppImages.hueCitadel,
          AppImages.halong,
        ],
      ),
      Trip(
        id: 'trip_danang_hoian_2026',
        title: 'Đà Nẵng – Hội An 4N3Đ',
        dateRangeLabel: '20.12 → 23.12.2026',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 23),
        destinations: const ['Đà Nẵng', 'Hội An'],
        dayCount: 4,
        budgetLimitVnd: 8000000,
        inviteCode: 'DNA2026',
        activities: [
          TripActivity(
            id: 'b1',
            dayIndex: 1,
            time: '08:00',
            title: 'Bãi biển Mỹ Khê',
            category: 'Tham quan',
            costVnd: 0,
            distanceKm: 2.0,
          ),
          TripActivity(
            id: 'b2',
            dayIndex: 2,
            time: '09:00',
            title: 'Cầu Vàng Bà Nà',
            category: 'Tham quan',
            costVnd: 900000,
            distanceKm: 25.0,
          ),
          TripActivity(
            id: 'b3',
            dayIndex: 3,
            time: '17:00',
            title: 'Phố cổ Hội An – thả đèn hoa đăng',
            category: 'Tham quan',
            costVnd: 150000,
            distanceKm: 30.0,
          ),
        ],
        expenses: [
          TripExpense(
            id: 'e_b1',
            title: 'Khách sạn ven biển',
            category: 'Lưu trú',
            amountVnd: 2400000,
            paidBy: 'Nghia0183',
            dateLabel: '20/12/2026',
            splitWith: ['Nghia0183', 'Matchaa'],
          ),
          TripExpense(
            id: 'e_b2',
            title: 'Vé Bà Nà Hills',
            category: 'Hoạt động',
            amountVnd: 1800000,
            paidBy: 'Matchaa',
            dateLabel: '21/12/2026',
            splitWith: ['Nghia0183', 'Matchaa'],
          ),
        ],
        members: [
          TripMember(
            id: 'm_b1',
            name: 'Nghia0183 (Chủ trip)',
            role: 'owner',
            avatar: AppImages.man2,
          ),
          TripMember(
            id: 'm_b2',
            name: 'Matchaa',
            role: 'editor',
            avatar: AppImages.man3,
          ),
        ],
        notes: [
          TripNote(id: 'n_b1', text: 'Đặt vé Bà Nà trước 1 ngày', isTodo: true),
        ],
        memoryLabels: ['Biển Mỹ Khê bình minh', 'Đèn lồng Hội An'],
        coverImage: AppImages.hoiAnLanterns,
        galleryImages: const [
          AppImages.hoiAnLanterns,
          AppImages.hoiAnTown,
          AppImages.daNangBeach,
          AppImages.goldenBridge,
        ],
      ),
      Trip(
        id: 'trip_sapa_2026',
        title: 'Sa Pa săn mây 3N2Đ',
        dateRangeLabel: '09.01 → 11.01.2027',
        startDate: DateTime(2027, 1, 9),
        endDate: DateTime(2027, 1, 11),
        destinations: const ['Sa Pa'],
        dayCount: 3,
        budgetLimitVnd: 5000000,
        inviteCode: 'SAPA2027',
        activities: [
          TripActivity(
            id: 'c1',
            dayIndex: 1,
            time: '05:30',
            title: 'Săn mây đồi chè Ô Quy Hồ',
            category: 'Tham quan',
            costVnd: 100000,
            distanceKm: 12.0,
          ),
          TripActivity(
            id: 'c2',
            dayIndex: 2,
            time: '08:00',
            title: 'Trekking thung lũng Mường Hoa',
            category: 'Hoạt động',
            costVnd: 350000,
            distanceKm: 8.0,
          ),
        ],
        expenses: [
          TripExpense(
            id: 'e_c1',
            title: 'Homestay bản Tả Van',
            category: 'Lưu trú',
            amountVnd: 900000,
            paidBy: 'Maya',
            dateLabel: '09/01/2027',
            splitWith: ['Maya', 'Linsie'],
          ),
        ],
        members: [
          TripMember(
            id: 'm_c1',
            name: 'Maya (Chủ trip)',
            role: 'owner',
            avatar: AppImages.woman1,
          ),
          TripMember(
            id: 'm_c2',
            name: 'Linsie',
            role: 'editor',
            avatar: AppImages.woman4,
          ),
        ],
        notes: [
          TripNote(
            id: 'n_c1',
            text: 'Mang áo ấm, Sa Pa dưới 10 độ',
            isTodo: true,
          ),
        ],
        memoryLabels: ['Biển mây Ô Quy Hồ', 'Ruộng bậc thang Mường Hoa'],
        coverImage: AppImages.saPaTerraces,
        galleryImages: const [
          AppImages.saPaTerraces,
          AppImages.mountainClouds,
          AppImages.haGiang,
        ],
      ),
    ];
  }

  @override
  Future<Trip?> getPublicTrip(String tripId) async {
    final trips = await getTrips();
    for (final t in trips) {
      if (t.id == tripId) return t;
    }
    return null;
  }

  @override
  Future<Trip> cloneTrip(String tripId, {String? title}) async {
    final trips = await getTrips();
    final orig = trips.firstWhere(
      (t) => t.id == tripId,
      orElse: () => trips.first,
    );
    final created = await createTrip(
      title: (title?.trim().isNotEmpty == true)
          ? title!.trim()
          : 'Bản sao của ${orig.title}',
      destinations: orig.destinations,
      dayCount: orig.dayCount,
      budgetLimitVnd: orig.budgetLimitVnd,
      startDate: orig.startDate,
      endDate: orig.endDate,
    );
    // Mock: giữ lại lịch trình gốc (createTrip chỉ sinh hoạt động chung
    // chung từ tên điểm đến).
    return created.copyWith(activities: orig.activities);
  }

  @override
  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final firstDest = destinations.isNotEmpty ? destinations.first : '';
    final cover = firstDest.contains('Hội An')
        ? AppImages.hoiAnLanterns
        : firstDest.contains('Sa Pa')
        ? AppImages.saPaTerraces
        : firstDest.contains('Đà Nẵng')
        ? AppImages.daNangBeach
        : firstDest.contains('Huế')
        ? AppImages.hueTemple
        : firstDest.contains('Hà Nội')
        ? AppImages.hanoiLake
        : firstDest.contains('Hạ Long')
        ? AppImages.halong
        : AppImages.travelPlan;
    return Trip(
      id: 'trip_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      dateRangeLabel: formatTripDateRange(startDate, endDate, dayCount),
      startDate: startDate,
      endDate: endDate ?? startDate,
      destinations: destinations,
      dayCount: dayCount,
      budgetLimitVnd: budgetLimitVnd,
      inviteCode: 'OD${DateTime.now().millisecond.toString().padLeft(4, '0')}',
      activities: destinations.asMap().entries.map((e) {
        return TripActivity(
          id: 'act_${e.key}',
          dayIndex: (e.key % dayCount) + 1,
          time: '09:00',
          title: 'Khám phá ${e.value}',
          category: 'Tham quan',
          costVnd: 0,
        );
      }).toList(),
      expenses: const [],
      members: const [TripMember(id: 'm_me', name: 'Bạn', role: 'owner')],
      notes: const [
        TripNote(id: 'n_init', text: 'Kiểm tra giấy tờ tùy thân', isTodo: true),
      ],
      memoryLabels: const [],
      coverImage: cover,
      galleryImages: [cover],
    );
  }

  @override
  Future<Trip?> joinByCode(String code, String userName) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.length < 4) return null;
    return createTrip(
      title: 'Chuyến đi $normalized',
      destinations: ['Đà Nẵng', 'Hội An'],
      dayCount: 3,
      budgetLimitVnd: 6000000,
    );
  }

  @override
  Future<TripActivity> addActivity(
    String tripId,
    TripActivity activity,
  ) async => activity;

  @override
  Future<TripExpense> addExpense(String tripId, TripExpense expense) async =>
      expense;

  @override
  Future<TripNote> addNote(
    String tripId,
    String text, {
    bool isTodo = false,
  }) async => TripNote(
    id: 'n_${DateTime.now().millisecondsSinceEpoch}',
    text: text.trim(),
    isTodo: isTodo,
  );

  @override
  Future<bool> toggleNote(
    String tripId,
    String noteId,
    bool currentDone,
  ) async => !currentDone;

  @override
  Future<WalletSummary> getWallet() async => const WalletSummary(
    stars: 0,
    aiCredits: 500,
    isPro: false,
    totalExpenseVnd: 9868104,
    settlements: [
      SettlementItem(
        from: 'Minh Anh',
        to: 'Kim',
        amountVnd: 822342,
        tripTitle: 'Huế 3N2D 2026',
      ),
    ],
  );

  @override
  Future<List<String>> generateAiTrip({
    required String destination,
    required int days,
    required String style,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return [
      'Ngày 1: Đến $destination · Nhận phòng & thưởng thức đặc sản ($style)',
      'Ngày 2: Khám phá điểm nổi bật quanh $destination · Cafe ngắm cảnh',
      if (days >= 3) 'Ngày 3: Mua quà đặc sản & check-in trước giờ về',
    ];
  }

  // --- P1-6 mock: quản lý thành viên ---

  final List<TripInvitation> _pendingInvitations = [];
  final List<TripAccessRequest> _pendingRequests = [];

  @override
  Future<void> inviteMember(String tripId, String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pendingInvitations.add(
      TripInvitation(
        id: 'inv_${DateTime.now().millisecondsSinceEpoch}',
        tripId: tripId,
        inviteeId: userId,
      ),
    );
  }

  @override
  Future<List<TripInvitation>> listPendingInvitations() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_pendingInvitations);
  }

  @override
  Future<void> respondInvitation(String invitationId, bool accept) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pendingInvitations.removeWhere((i) => i.id == invitationId);
  }

  @override
  Future<List<TripAccessRequest>> listPendingAccessRequests() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_pendingRequests);
  }

  @override
  Future<void> respondAccessRequest(String requestId, bool approve) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pendingRequests.removeWhere((r) => r.id == requestId);
  }

  @override
  Future<void> requestAccess(String tripId, String message) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pendingRequests.add(
      TripAccessRequest(
        id: 'req_${DateTime.now().millisecondsSinceEpoch}',
        tripId: tripId,
        message: message.isEmpty ? null : message,
      ),
    );
  }

  @override
  Future<void> deleteTrip(String tripId) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
}

class RemoteTripRepository implements TripRepository {
  RemoteTripRepository(this._dioClient);

  final DioClient _dioClient;

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _ddMmYyyy(String? raw) {
    final dt = raw != null ? DateTime.tryParse(raw) : null;
    if (dt == null) return raw ?? 'Hôm nay';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  Future<Map<String, String>> _loadUserNames() async {
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.users,
        queryParameters: const {'limit': 100},
      );
      final map = <String, String>{};
      for (final raw in res.data ?? const []) {
        if (raw is Map<String, dynamic>) {
          final id = raw['id'] as String?;
          final name =
              (raw['displayName'] as String?) ??
              (raw['username'] as String?) ??
              '';
          if (id != null && id.isNotEmpty) map[id] = name;
        }
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  Trip _mapApiTrip(
    Map<String, dynamic> detail,
    List<dynamic> rawExpenses,
    Map<String, String> names,
  ) {
    final start = detail['startDate'] is String
        ? DateTime.tryParse(detail['startDate'] as String)
        : null;
    final end = detail['endDate'] is String
        ? DateTime.tryParse(detail['endDate'] as String)
        : null;
    final rawDests = detail['destinations'] as List<dynamic>? ?? const [];
    final activities = rawDests.map((raw) {
      final m = raw as Map<String, dynamic>;
      return TripActivity(
        id: m['id'] as String? ?? '',
        dayIndex: (m['dayIndex'] as num?)?.toInt() ?? 1,
        time: m['startTime'] as String? ?? '09:00',
        title: m['name'] as String? ?? '',
        category: 'Tham quan',
        costVnd: (m['priceMinor'] as num?)?.toInt() ?? 0,
        note: m['note'] as String?,
      );
    }).toList();
    final maxActDay = activities.fold<int>(
      1,
      (mx, a) => a.dayIndex > mx ? a.dayIndex : mx,
    );
    final dayCount = (start != null && end != null)
        ? (end.difference(start).inDays + 1).clamp(1, 365)
        : maxActDay;
    final members = (detail['members'] as List<dynamic>? ?? const []).map((
      raw,
    ) {
      final m = raw as Map<String, dynamic>;
      final uid = m['userId'] as String? ?? '';
      return TripMember(
        id: uid,
        name: names[uid] ?? uid,
        role: m['role'] as String? ?? 'member',
      );
    }).toList();
    final expenses = rawExpenses.map((raw) {
      final e = raw as Map<String, dynamic>;
      final payerId = e['payerId'] as String? ?? '';
      final splits = (e['splits'] as List<dynamic>? ?? const []).map((s) {
        final uid = (s as Map<String, dynamic>)['userId'] as String? ?? '';
        return names[uid] ?? uid;
      }).toList();
      final cat = e['category'] as String? ?? 'Khác';
      final desc = (e['description'] as String?)?.trim();
      return TripExpense(
        id: e['id'] as String? ?? '',
        title: (desc != null && desc.isNotEmpty) ? desc : cat,
        category: cat,
        amountVnd:
            (e['amountMinor'] as num?)?.toInt() ??
            (e['amount'] as num?)?.toInt() ??
            0,
        paidBy: names[payerId] ?? payerId,
        dateLabel: _ddMmYyyy(e['date'] as String?),
        splitWith: splits,
      );
    }).toList();
    final destNames = activities
        .map((a) => a.title)
        .where((s) => s.isNotEmpty)
        .toList();
    return Trip(
      id: detail['id'] as String? ?? '',
      title: detail['title'] as String? ?? '',
      dateRangeLabel: formatTripDateRange(start, end, dayCount),
      startDate: start,
      endDate: end,
      destinations: destNames,
      dayCount: dayCount,
      budgetLimitVnd: (detail['budgetMinor'] as num?)?.toInt() ?? 0,
      inviteCode: detail['inviteCode'] as String? ?? '',
      activities: activities,
      expenses: expenses,
      members: members,
      notes: const [],
      memoryLabels: const [],
      // Ảnh bìa server (vd "/uploads/...") — màn hình tự nối base URL
      // khi hiển thị; rỗng = UI dùng ảnh theo điểm đến.
      coverImage: detail['coverImage'] as String? ?? '',
    );
  }

  @override
  Future<List<Trip>> getTrips() async {
    final names = await _loadUserNames();
    // P1-10: lưu danh sách + chi tiết + chi phí từng trip để hiển thị
    // lại khi mất mạng.
    List<dynamic> rawList;
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.trips,
        queryParameters: const {'limit': 50},
      );
      rawList = res.data ?? const [];
      await OfflineCache.instance.put('trips:list', rawList);
    } on DioException catch (e) {
      if (!OfflineCache.isNetworkError(e)) rethrow;
      final cached = await OfflineCache.instance.get('trips:list');
      if (cached == null) rethrow;
      rawList = (cached as List?) ?? const [];
    }
    final trips = <Trip>[];
    for (final item in rawList) {
      final summary = item as Map<String, dynamic>;
      final id = summary['id'] as String? ?? '';
      if (id.isEmpty) continue;
      Map<String, dynamic> detail = summary;
      List<dynamic> expenses = const [];
      try {
        final dRes = await _dioClient.dio.get<Map<String, dynamic>>(
          '${ApiConfig.trips}/$id',
        );
        if (dRes.data != null) {
          detail = dRes.data!;
          await OfflineCache.instance.put('trips:detail:$id', detail);
        }
      } catch (_) {
        final cachedDetail =
            await OfflineCache.instance.get('trips:detail:$id');
        if (cachedDetail is Map<String, dynamic>) detail = cachedDetail;
      }
      try {
        final eRes = await _dioClient.dio.get<List<dynamic>>(
          ApiConfig.personalExpenses,
          queryParameters: {'tripId': id, 'limit': 100},
        );
        expenses = eRes.data ?? const [];
        await OfflineCache.instance.put('trips:expenses:$id', expenses);
      } catch (_) {
        final cachedExpenses =
            await OfflineCache.instance.get('trips:expenses:$id');
        if (cachedExpenses is List) expenses = cachedExpenses;
      }
      trips.add(_mapApiTrip(detail, expenses, names));
    }
    return trips;
  }

  @override
  Future<Trip?> getPublicTrip(String tripId) async {
    try {
      final res = await _dioClient.dio.get<Map<String, dynamic>>(
        '${ApiConfig.publicTrips}/$tripId',
      );
      final names = await _loadUserNames();
      return _mapApiTrip(res.data ?? const {}, const [], names);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Trip> cloneTrip(String tripId, {String? title}) async {
    final detailRes = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.publicTrips}/$tripId',
    );
    final body = buildCloneRequestBody(detailRes.data ?? const {}, title: title);
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.trips,
      data: body,
    );
    final names = await _loadUserNames();
    return _mapApiTrip(res.data ?? const {}, const [], names);
  }

  @override
  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.trips,
      data: {
        'title': title,
        'destinations': [
          for (var i = 0; i < destinations.length; i++)
            {
              'name': destinations[i],
              'dayIndex': (i % dayCount) + 1,
              'orderIndex': i,
            },
        ],
        if (startDate != null) 'startDate': _isoDate(startDate),
        if (endDate != null) 'endDate': _isoDate(endDate),
        'budgetMinor': budgetLimitVnd,
        'currency': 'VND',
        'visibility': 'private',
      },
    );
    final names = await _loadUserNames();
    return _mapApiTrip(res.data ?? const {}, const [], names);
  }

  @override
  Future<Trip?> joinByCode(String code, String userName) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.tripsJoinByCode,
      data: {'code': code.trim()},
    );
    final names = await _loadUserNames();
    return _mapApiTrip(res.data ?? const {}, const [], names);
  }

  @override
  Future<TripActivity> addActivity(
    String tripId,
    TripActivity activity,
  ) async => activity;

  @override
  Future<TripExpense> addExpense(String tripId, TripExpense expense) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.personalExpenses,
      data: {
        'tripId': tripId,
        'amount': expense.amountVnd,
        'currency': 'VND',
        'description': expense.title,
        'category': expense.category,
        'date': _isoDate(DateTime.now()),
        'splitWith': const <String>[],
      },
    );
    final data = res.data ?? const {};
    return TripExpense(
      id: data['id'] as String? ?? expense.id,
      title: (data['description'] as String?) ?? expense.title,
      category: (data['category'] as String?) ?? expense.category,
      amountVnd: (data['amountMinor'] as num?)?.toInt() ?? expense.amountVnd,
      paidBy: expense.paidBy,
      dateLabel: _ddMmYyyy(data['date'] as String?),
      splitWith: expense.splitWith,
    );
  }

  @override
  Future<TripNote> addNote(
    String tripId,
    String text, {
    bool isTodo = false,
  }) async => TripNote(
    id: 'n_${DateTime.now().millisecondsSinceEpoch}',
    text: text.trim(),
    isTodo: isTodo,
  );

  @override
  Future<bool> toggleNote(
    String tripId,
    String noteId,
    bool currentDone,
  ) async => !currentDone;

  @override
  Future<WalletSummary> getWallet() async {
    final names = await _loadUserNames();
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.wallet,
    );
    final data = res.data ?? const {};
    var stars = 0;
    var credits = 5;
    try {
      final sRes = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.meStars,
      );
      stars = (sRes.data?['balance'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    try {
      final cRes = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.meAiCredits,
      );
      credits = (cRes.data?['balance'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    final expenses = data['expenses'] as List<dynamic>? ?? const [];
    final total = expenses.fold<int>(
      0,
      (sum, e) =>
          sum +
          (((e as Map<String, dynamic>)['amountMinor'] as num?)?.toInt() ?? 0),
    );
    final settlements = (data['debts'] as List<dynamic>? ?? const []).map((d) {
      final m = d as Map<String, dynamic>;
      final fromId = m['fromUserId'] as String? ?? '';
      final toId = m['toUserId'] as String? ?? '';
      return SettlementItem(
        from: names[fromId] ?? fromId,
        to: names[toId] ?? toId,
        amountVnd: (m['amount'] as num?)?.toInt() ?? 0,
        tripTitle: 'Quyết toán nhóm',
      );
    }).toList();
    return WalletSummary(
      stars: stars,
      aiCredits: credits,
      isPro: false,
      totalExpenseVnd: total,
      settlements: settlements,
    );
  }

  @override
  Future<List<String>> generateAiTrip({
    required String destination,
    required int days,
    required String style,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.aiTripGenerations,
      data: {
        'destinations': [destination],
        'preferences': {'days': days, 'style': style},
      },
    );
    final result = res.data?['result'] as Map<String, dynamic>?;
    final rawDays = result?['days'] as List<dynamic>? ?? const [];
    return rawDays.map((d) {
      final m = d as Map<String, dynamic>;
      final stops = (m['stops'] as List<dynamic>? ?? const []).join(' · ');
      return '${m['title'] ?? 'Ngày ${m['day'] ?? ''}'} — $stops';
    }).toList();
  }

  // --- P1-6: quản lý thành viên ---

  @override
  Future<void> inviteMember(String tripId, String userId) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/invitations',
      data: {'userId': userId},
    );
  }

  @override
  Future<List<TripInvitation>> listPendingInvitations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.tripsInvitationsPending,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TripInvitation.fromJson)
        .toList();
  }

  @override
  Future<void> respondInvitation(String invitationId, bool accept) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/invitations/$invitationId/${accept ? 'accept' : 'decline'}',
    );
  }

  @override
  Future<List<TripAccessRequest>> listPendingAccessRequests() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.tripsAccessRequestsPending,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TripAccessRequest.fromJson)
        .toList();
  }

  @override
  Future<void> respondAccessRequest(String requestId, bool approve) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/access-requests/$requestId/${approve ? 'approve' : 'reject'}',
    );
  }

  @override
  Future<void> requestAccess(String tripId, String message) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/access-requests',
      data: {'message': message},
    );
  }

  @override
  Future<void> deleteTrip(String tripId) async {
    await _dioClient.dio.delete<void>('${ApiConfig.trips}/$tripId');
  }
}

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  if (EnvConfig.useMock) return MockTripRepository();
  return RemoteTripRepository(ref.watch(dioClientProvider));
});
