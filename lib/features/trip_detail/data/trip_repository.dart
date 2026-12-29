import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/offline/offline_cache.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_images.dart';
import 'trip_itinerary_seed.dart';
import 'trip_models.dart';
import '../../auth/application/auth_provider.dart';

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
  Future<Trip> copyTrip(String tripId, {String? title});

  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  });
  /// Lưu một lộ trình gợi ý (màn Gợi ý lộ trình) thành chuyến đi thật
  /// với đúng các hoạt động đã chọn. Mock lưu local `tp_v1_trips`;
  /// Remote dùng `POST /trips` sẵn có rồi thêm từng hoạt động, không
  /// bịa endpoint riêng cho gợi ý.
  Future<Trip> createSuggestedTrip({
    required String title,
    required String city,
    required int dayCount,
    required int budgetLimitVnd,
    required List<TripActivity> activities,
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

  // quản lý thành viên trip.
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

/// Chuẩn hóa mã mời nhập tay hoặc dán từ link chia sẻ
/// (vd `https://travelplanner.app/join/DALAT2026`, `hue 2026`, `HUE-2026`).
String normalizeInviteCode(String raw) {
  var text = raw.trim();
  if (text.isEmpty) return '';
  if (text.contains('/')) {
    final withoutQuery = text.split('?').first.split('#').first;
    final parts = withoutQuery
        .split('/')
        .where((s) => s.trim().isNotEmpty)
        .toList();
    if (parts.isNotEmpty) text = parts.last;
  }
  return text.replaceAll(RegExp(r'[\s#-]+'), '').toUpperCase();
}

class MockTripRepository implements TripRepository {
  MockTripRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  /// Chủ trip mặc định cho chuyến người dùng tự tạo/nhân bản.
  static const _me = TripMember(
    id: 'm_congtung',
    name: 'Công Tùng',
    role: 'owner',
    avatar: AppImages.profileCongTung,
  );

  /// Mã mời dạng TP + 6 ký tự suy từ id chuyến (ổn định theo id).
  static String _inviteCodeFor(String tripId) {
    final digits = tripId.replaceAll(RegExp(r'\D'), '');
    final value = int.tryParse(digits) ?? tripId.hashCode.abs();
    final tail = value.toRadixString(36).toUpperCase();
    return 'TP${tail.padLeft(6, '0').substring(tail.length > 6 ? tail.length - 6 : 0)}';
  }

  /// "Chuyến của tôi" đã gộp dữ liệu mẫu với bản đã lưu trên máy:
  /// chuyến người dùng mới tạo (id usr_) lên trước, mới nhất trước;
  /// chuyến mẫu giữ thứ tự cũ (bản đã sửa thắng bản gốc). Bản đã lưu
  /// của chuyến công khai không lọt vào danh sách này.
  Future<List<Trip>> _mergedMyTrips() async {
    final merged = await _store.merged(
      LocalDemoStore.tripsKey,
      _seedMyTrips().map((t) => t.toJson()).toList(),
    );
    final trips = merged
        .map(Trip.fromJson)
        .where((t) => !publicSeedTripIds.contains(t.id))
        .toList();

    // Gộp thêm các chuyến dùng chung trên máy mà tài khoản hiện tại là thành viên.
    final meName = LocalDemoStore.activeUserDisplayName.trim().toLowerCase();
    final meScope = (LocalDemoStore.activeUserScope ?? '').trim().toLowerCase();
    final existingIds = {for (final t in trips) t.id};
    for (final raw in await _store.readList(LocalDemoStore.sharedTripsKey)) {
      final shared = Trip.fromJson(raw);
      if (existingIds.contains(shared.id)) continue;
      final isMember = shared.members.any((m) {
        final mn = m.name.trim().toLowerCase();
        final mid = m.id.trim().toLowerCase();
        return (meName.isNotEmpty && mn == meName) ||
            (meScope.isNotEmpty && (mn == meScope || mid.contains(meScope)));
      });
      if (isMember) {
        trips.add(shared);
        existingIds.add(shared.id);
      }
    }
    final userTrips = <(int, Trip)>[];
    final seedTrips = <Trip>[];
    for (var i = 0; i < trips.length; i++) {
      if (trips[i].id.startsWith('usr_')) {
        userTrips.add((i, trips[i]));
      } else {
        seedTrips.add(trips[i]);
      }
    }
    // id usr_<epochMs>[_số đếm]: epoch lớn hơn = mới hơn; cùng epoch
    // thì vị trí lưu sau là mới hơn.
    int epochOf(Trip t) =>
        int.tryParse(t.id.substring(4).split('_').first) ?? 0;
    userTrips.sort((a, b) {
      final byEpoch = epochOf(b.$2).compareTo(epochOf(a.$2));
      return byEpoch != 0 ? byEpoch : b.$1.compareTo(a.$1);
    });
    return [for (final e in userTrips) e.$2, ...seedTrips];
  }

  /// Tìm 1 chuyến theo id trong chuyến của tôi (đã gộp), bản đã lưu
  /// của chuyến công khai, rồi tới chuyến công khai mẫu. Chuyến đã bị
  /// xóa (ẩn) thì coi như không tồn tại.
  Future<Trip?> _findTrip(String tripId) async {
    final hidden = await _store.hiddenSeedIds(LocalDemoStore.tripsKey);
    if (hidden.contains(tripId)) return null;
    for (final t in await _mergedMyTrips()) {
      if (t.id == tripId) return t;
    }
    for (final json in await _store.readList(LocalDemoStore.tripsKey)) {
      if (json['id'] == tripId) return Trip.fromJson(json);
    }
    for (final t in publicSeedTrips()) {
      if (t.id == tripId) return t;
    }
    return null;
  }

  Future<void> _saveTrip(Trip trip) async {
    final json = trip.toJson();
    await _store.upsert(LocalDemoStore.tripsKey, json);
    await _store.upsert(LocalDemoStore.sharedTripsKey, json);
  }

  @override
  Future<List<Trip>> getTrips() async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    return _mergedMyTrips();
  }

  /// Danh sách chuyến local không chờ giả lập mạng, cho nơi cần dữ
  /// liệu ngay (vd dựng nhóm chat chuyến trong danh sách Chat).
  Future<List<Trip>> loadLocalTrips() => _mergedMyTrips();

  List<Trip> get offlineSamples => _seedMyTrips();

  /// Chuyến mẫu thuộc "chuyến của tôi" theo từng tài khoản đang đăng nhập.
  List<Trip> _seedMyTrips() {
    if (!LocalDemoStore.isDefaultDemoAccount) {
      final meName = LocalDemoStore.activeUserDisplayName;
      final scope = LocalDemoStore.activeUserScope ?? 'user';
      return [
        Trip(
          id: 'trip_${scope}_dalat_2026',
          title: 'Đà Lạt Chill 3N2D ($meName)',
          dateRangeLabel: '18.12 → 20.12.2026',
          startDate: DateTime(2026, 12, 18),
          endDate: DateTime(2026, 12, 20),
          destinations: const ['Đà Lạt'],
          dayCount: 3,
          budgetLimitVnd: 6500000,
          inviteCode: 'DL${scope.substring(0, scope.length > 4 ? 4 : scope.length).toUpperCase()}26',
          activities: [
            TripActivity(
              id: 'a_${scope}_1',
              dayIndex: 1,
              time: '08:00',
              title: 'Cà phê Túi Mơ To',
              category: 'Đồ uống',
              costVnd: 120000,
            ),
            TripActivity(
              id: 'a_${scope}_2',
              dayIndex: 1,
              time: '12:00',
              title: 'Lẩu gà lá é Tao Ngộ',
              category: 'Nhà hàng',
              costVnd: 350000,
            ),
            TripActivity(
              id: 'a_${scope}_3',
              dayIndex: 2,
              time: '05:30',
              title: 'Đồi chè Cầu Đất săn mây',
              category: 'Tham quan',
              costVnd: 100000,
            ),
          ],
          expenses: const [],
          members: [
            TripMember(
              id: 'm_$scope',
              name: meName,
              role: 'owner',
              avatar: AppImages.woman2,
            ),
            const TripMember(
              id: 'm_congtung',
              name: 'Công Tùng',
              role: 'member',
              avatar: AppImages.profileCongTung,
            ),
          ],
          notes: const [
            TripNote(id: 'n_1', text: 'Mang áo khoác ấm cho buổi tối Đà Lạt'),
          ],
          memoryLabels: const ['Săn mây', 'Cà phê'],
          coverImage: AppImages.mountainClouds,
          galleryImages: const [AppImages.mountainClouds],
        ),
      ];
    }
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
            splitWith: [
              'Kim',
              'Minh Anh',
              'Linh',
              'Tuấn Anh',
              'Thu Hằng',
              'Đức Huy',
              'Phương Thảo',
              'Quốc Bảo',
              'Ngọc Mai',
              'Văn Nam',
              'Khánh Vy',
              'Hoàng Long',
            ],
          ),
          TripExpense(
            id: 'e2',
            title: 'Thuê xe di chuyển',
            category: 'Di chuyển',
            amountVnd: 158000,
            paidBy: 'Minh Anh',
            dateLabel: '13/11/2026',
            splitWith: [
              'Kim',
              'Minh Anh',
              'Linh',
              'Tuấn Anh',
              'Thu Hằng',
              'Đức Huy',
              'Phương Thảo',
              'Quốc Bảo',
              'Ngọc Mai',
              'Văn Nam',
              'Khánh Vy',
              'Hoàng Long',
            ],
          ),
          TripExpense(
            id: 'e3',
            title: 'Vé tham quan di tích',
            category: 'Hoạt động',
            amountVnd: 2900000,
            paidBy: 'Kim',
            dateLabel: '14/11/2026',
            splitWith: [
              'Kim',
              'Minh Anh',
              'Linh',
              'Tuấn Anh',
              'Thu Hằng',
              'Đức Huy',
              'Phương Thảo',
              'Quốc Bảo',
              'Ngọc Mai',
              'Văn Nam',
              'Khánh Vy',
              'Hoàng Long',
            ],
          ),
          TripExpense(
            id: 'e4',
            title: 'Chi phí phát sinh & quà',
            category: 'Khác',
            amountVnd: 4130104,
            paidBy: 'Linh',
            dateLabel: '15/11/2026',
            splitWith: [
              'Kim',
              'Minh Anh',
              'Linh',
              'Tuấn Anh',
              'Thu Hằng',
              'Đức Huy',
              'Phương Thảo',
              'Quốc Bảo',
              'Ngọc Mai',
              'Văn Nam',
              'Khánh Vy',
              'Hoàng Long',
            ],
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
          TripMember(
            id: 'm3',
            name: 'Linh',
            role: 'viewer',
            avatar: AppImages.woman3,
          ),
          TripMember(
            id: 'm4',
            name: 'Tuấn Anh',
            role: 'editor',
            avatar: AppImages.man1,
          ),
          TripMember(
            id: 'm5',
            name: 'Thu Hằng',
            role: 'editor',
            avatar: AppImages.woman4,
          ),
          TripMember(
            id: 'm6',
            name: 'Đức Huy',
            role: 'editor',
            avatar: AppImages.man2,
          ),
          TripMember(
            id: 'm7',
            name: 'Phương Thảo',
            role: 'viewer',
            avatar: AppImages.woman1,
          ),
          TripMember(
            id: 'm8',
            name: 'Quốc Bảo',
            role: 'editor',
            avatar: AppImages.man3,
          ),
          TripMember(
            id: 'm9',
            name: 'Ngọc Mai',
            role: 'viewer',
            avatar: AppImages.woman2,
          ),
          TripMember(
            id: 'm10',
            name: 'Văn Nam',
            role: 'editor',
            avatar: AppImages.man1,
          ),
          TripMember(
            id: 'm11',
            name: 'Khánh Vy',
            role: 'viewer',
            avatar: AppImages.woman3,
          ),
          TripMember(
            id: 'm12',
            name: 'Hoàng Long',
            role: 'editor',
            avatar: AppImages.man2,
          ),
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
    await Future<void>.delayed(const Duration(milliseconds: 160));
    return _findTrip(tripId);
  }

  @override
  Future<Trip> copyTrip(String tripId, {String? title}) async {
    final orig = await _findTrip(tripId);
    if (orig == null) {
      throw StateError('Không tìm thấy chuyến đi để nhân bản: $tripId');
    }
    final id = LocalDemoStore.newUserId();
    final copied = orig.copyWith(
      id: id,
      title: (title?.trim().isNotEmpty == true)
          ? title!.trim()
          : 'Bản sao của ${orig.title}',
      inviteCode: _inviteCodeFor(id),
      // Chi phí sao chép thành của mình: tự trả và tự chia.
      expenses: [
        for (final e in orig.expenses)
          TripExpense(
            id: e.id,
            title: e.title,
            category: e.category,
            amountVnd: e.amountVnd,
            paidBy: 'Công Tùng',
            dateLabel: e.dateLabel,
            splitWith: const ['Công Tùng'],
          ),
      ],
      members: const [_me],
    );
    await _saveTrip(copied);
    return copied;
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
    final id = LocalDemoStore.newUserId();
    final firstDest = destinations.isNotEmpty ? destinations.first : '';
    final cover = coverImageForDestination(firstDest);
    final effectiveEnd =
        endDate ??
        startDate?.add(Duration(days: dayCount > 0 ? dayCount - 1 : 0));
    final trip = Trip(
      id: id,
      title: title,
      dateRangeLabel: formatTripDateRange(startDate, effectiveEnd, dayCount),
      startDate: startDate,
      endDate: effectiveEnd,
      destinations: destinations,
      dayCount: dayCount,
      budgetLimitVnd: budgetLimitVnd,
      inviteCode: _inviteCodeFor(id),
      // Lịch trình từng ngày sinh từ điểm đến thật theo thành phố.
      activities: generateTripItinerary(
        idPrefix: id,
        destinations: destinations,
        dayCount: dayCount,
      ),
      expenses: const [],
      members: const [_me],
      notes: const [
        TripNote(id: 'n_init', text: 'Kiểm tra giấy tờ tùy thân', isTodo: true),
      ],
      memoryLabels: const [],
      coverImage: cover,
      galleryImages: [cover],
    );
    await _saveTrip(trip);
    return trip;
  }

  @override
  Future<Trip> createSuggestedTrip({
    required String title,
    required String city,
    required int dayCount,
    required int budgetLimitVnd,
    required List<TripActivity> activities,
  }) async {
    final id = LocalDemoStore.newUserId();
    final cover = coverImageForDestination(city);
    final trip = Trip(
      id: id,
      title: title,
      dateRangeLabel: formatTripDateRange(null, null, dayCount),
      destinations: [city],
      dayCount: dayCount,
      budgetLimitVnd: budgetLimitVnd,
      inviteCode: _inviteCodeFor(id),
      // Giữ đúng gợi ý đã chọn; gắn tiền tố id chuyến vào id hoạt động
      // để hai chuyến lưu từ cùng một gợi ý không trùng id hoạt động.
      activities: [
        for (final a in activities)
          TripActivity(
            id: '${id}_${a.id}',
            dayIndex: a.dayIndex,
            time: a.time,
            title: a.title,
            category: a.category,
            costVnd: a.costVnd,
            distanceKm: a.distanceKm,
            note: a.note,
          ),
      ],
      expenses: const [],
      members: const [_me],
      notes: const [
        TripNote(id: 'n_init', text: 'Kiểm tra giấy tờ tùy thân', isTodo: true),
      ],
      memoryLabels: const [],
      coverImage: cover,
      galleryImages: [cover],
    );
    await _saveTrip(trip);
    return trip;
  }

  @override
  Future<Trip?> joinByCode(String code, String userName) async {
    final normalized = normalizeInviteCode(code);
    if (normalized.length < 4) return null;

    // 1. Khớp với chuyến đi đã có trong danh sách của tôi -> trả về ngay.
    final myTrips = await _mergedMyTrips();
    for (final t in myTrips) {
      if (normalizeInviteCode(t.inviteCode) == normalized) {
        final hasMe = t.members.any(
          (m) => m.name.toLowerCase() == userName.trim().toLowerCase(),
        );
        if (hasMe) return t;
        final updated = t.copyWith(
          members: [
            ...t.members,
            TripMember(
              id: 'm_join_${DateTime.now().millisecondsSinceEpoch}',
              name: userName.trim().isEmpty ? 'Bạn' : userName.trim(),
              role: 'member',
              avatar: AppImages.profileCongTung,
            ),
          ],
        );
        await _saveTrip(updated);
        return updated;
      }
    }

    // 1.5. Khớp với chuyến đi do tài khoản khác tạo/chia sẻ trên máy (sharedTripsKey)
    for (final raw in await _store.readList(LocalDemoStore.sharedTripsKey)) {
      final shared = Trip.fromJson(raw);
      if (normalizeInviteCode(shared.inviteCode) == normalized) {
        final meName = userName.trim().isEmpty ? 'Bạn' : userName.trim();
        final hasMe = shared.members.any(
          (m) => m.name.trim().toLowerCase() == meName.toLowerCase(),
        );
        final updated = hasMe
            ? shared
            : shared.copyWith(
                members: [
                  ...shared.members,
                  TripMember(
                    id: 'm_join_${DateTime.now().millisecondsSinceEpoch}',
                    name: meName,
                    role: 'member',
                    avatar: AppImages.woman2,
                  ),
                ],
              );
        await _saveTrip(updated);
        return updated;
      }
    }

    // 2. Khớp với chuyến công khai mẫu (DALAT2026, QTRI2026, HNFOOD26...)
    // -> tham gia đúng chuyến đó và lưu vào danh sách của tôi.
    for (final seed in publicSeedTrips()) {
      if (normalizeInviteCode(seed.inviteCode) == normalized) {
        final joinedId = 'usr_${DateTime.now().millisecondsSinceEpoch}';
        final meName = userName.trim().isEmpty ? 'Bạn' : userName.trim();
        final hasMe = seed.members.any(
          (m) => m.name.toLowerCase() == meName.toLowerCase(),
        );
        final joined = seed.copyWith(
          id: joinedId,
          inviteCode: seed.inviteCode,
          members: [
            ...seed.members,
            if (!hasMe)
              TripMember(
                id: 'm_join_${DateTime.now().millisecondsSinceEpoch}',
                name: meName,
                role: 'member',
                avatar: AppImages.profileCongTung,
              ),
          ],
        );
        await _saveTrip(joined);
        return joined;
      }
    }

    // 3. Mã mời tùy chỉnh khác (tối thiểu 4 ký tự) -> tạo chuyến tham gia local.
    final created = await createTrip(
      title: 'Chuyến đi $normalized',
      destinations: const ['Đà Nẵng', 'Hội An'],
      dayCount: 3,
      budgetLimitVnd: 6000000,
    );
    final withCode = created.copyWith(inviteCode: normalized);
    await _saveTrip(withCode);
    return withCode;
  }

  // Thêm/sửa trên chuyến mẫu hay chuyến tự tạo đều lưu toàn bộ bản đã
  // sửa; nhờ gộp dữ liệu, bản đã sửa thắng bản mẫu gốc khi mở lại app.
  // Không tìm thấy chuyến thì vẫn trả object như cũ, không throw.

  @override
  Future<TripActivity> addActivity(String tripId, TripActivity activity) async {
    final trip = await _findTrip(tripId);
    if (trip != null) {
      await _saveTrip(
        trip.copyWith(activities: [...trip.activities, activity]),
      );
    }
    return activity;
  }

  @override
  Future<TripExpense> addExpense(String tripId, TripExpense expense) async {
    final trip = await _findTrip(tripId);
    if (trip != null) {
      // Khoản mới nhất đứng đầu, khớp cách provider cập nhật state.
      await _saveTrip(trip.copyWith(expenses: [expense, ...trip.expenses]));
    }
    return expense;
  }

  @override
  Future<TripNote> addNote(
    String tripId,
    String text, {
    bool isTodo = false,
  }) async {
    final note = TripNote(
      id: 'n_${DateTime.now().millisecondsSinceEpoch}',
      text: text.trim(),
      isTodo: isTodo,
    );
    final trip = await _findTrip(tripId);
    if (trip != null) {
      await _saveTrip(trip.copyWith(notes: [...trip.notes, note]));
    }
    return note;
  }

  @override
  Future<bool> toggleNote(
    String tripId,
    String noteId,
    bool currentDone,
  ) async {
    final trip = await _findTrip(tripId);
    if (trip != null && trip.notes.any((n) => n.id == noteId)) {
      await _saveTrip(
        trip.copyWith(
          notes: [
            for (final n in trip.notes)
              n.id == noteId ? n.copyWith(done: !currentDone) : n,
          ],
        ),
      );
    }
    return !currentDone;
  }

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

  // --- quản lý thành viên (dữ liệu mẫu) ---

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
    // Thêm luôn vào danh sách thành viên của chuyến & lưu vào sharedTripsKey
    // để khi đổi sang tài khoản được mời (vd kimdidau) thấy ngay chuyến đi & nhóm chat.
    final trip = await _findTrip(tripId);
    if (trip != null) {
      final cleanId = userId.trim();
      final exists = trip.members.any(
        (m) =>
            m.id.toLowerCase() == cleanId.toLowerCase() ||
            m.name.toLowerCase() == cleanId.toLowerCase(),
      );
      if (!exists && cleanId.isNotEmpty) {
        final updated = trip.copyWith(
          members: [
            ...trip.members,
            TripMember(
              id: cleanId,
              name: cleanId,
              role: 'member',
              avatar: AppImages.woman2,
            ),
          ],
        );
        await _saveTrip(updated);
      }
    }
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
    if (tripId.startsWith('usr_')) {
      await _store.removeById(LocalDemoStore.tripsKey, tripId);
    } else {
      // Chuyến mẫu/công khai: gỡ bản đã lưu (nếu có) rồi ẩn id mẫu để
      // mở lại app không hiện lại.
      await _store.removeById(LocalDemoStore.tripsKey, tripId);
      await _store.hideSeed(LocalDemoStore.tripsKey, tripId);
    }
  }
}

class OfflineTripDataUnavailable implements Exception {
  const OfflineTripDataUnavailable();

  static const message = 'Offline - no cached trips';

  @override
  String toString() => message;
}

class RemoteTripRepository implements TripRepository {
  RemoteTripRepository(this._dioClient, {
    this.userId,
    this.isCurrentAccount,
  });

  final String? userId;
  final bool Function()? isCurrentAccount;

  String? get _snapshotKey => userId == null
      ? null
      : 'trips:v2:${EnvConfig.apiBaseUrl}:$userId';

  Future<void> saveSnapshot(List<Trip> trips) async {
    try {
      final key = _snapshotKey;
      if (key == null || isCurrentAccount?.call() == false) return;
      await OfflineCache.instance.put(
        key,
        trips.map((t) => t.toJson()).toList(),
      );
    } catch (_) {}
  }

  Future<List<Trip>?> _readSnapshot() async {
    try {
      final key = _snapshotKey;
      if (key == null || isCurrentAccount?.call() == false) return null;
      final data = await OfflineCache.instance.get(key);
      if (data is! List) return null;
      return data.whereType<Map<String, dynamic>>()
          .map(Trip.fromJson).toList();
    } catch (_) {
      return null;
    }
  }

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
    try {
      final rawList = await _fetchAll(ApiConfig.trips);
      final names = await _loadUserNames();
      final trips = <Trip>[];

      for (final raw in rawList) {
        final summary = raw as Map<String, dynamic>;
        final id = summary['id'] as String? ?? '';
        if (id.isEmpty) continue;

        final detailRes = await _dioClient.dio
            .get<Map<String, dynamic>>('${ApiConfig.trips}/$id');

        final detail = detailRes.data;
        if (detail == null) {
          throw StateError('Missing trip detail');
        }

        final expenses = await _fetchAll(
          ApiConfig.personalExpenses,
          query: {'tripId': id},
        );

        trips.add(_mapApiTrip(detail, expenses, names));
      }

      if (isCurrentAccount?.call() == false) {
        throw StateError('Account changed');
      }

      await saveSnapshot(trips);
      return trips;
    } catch (e) {
      if (!OfflineCache.isNetworkError(e)) rethrow;

      final cached = await _readSnapshot();
      if (cached != null && cached.isNotEmpty) return cached;
      throw const OfflineTripDataUnavailable();
    }
  }

  Future<List<dynamic>> _fetchAll(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    const limit = 20;
    final result = <dynamic>[];
    final seenIds = <String>{};

    for (var skip = 0; ; skip += limit) {
      final res = await _dioClient.dio.get<List<dynamic>>(
        path,
        queryParameters: {
          ...query,
          'skip': skip,
          'limit': limit,
        },
      );

      final page = res.data ?? const [];
      var added = 0;

      for (final item in page) {
        if (item is Map<String, dynamic>) {
          final id = item['id']?.toString() ?? '';
          if (id.isNotEmpty && seenIds.add(id)) {
            result.add(item);
            added++;
          }
        }
      }

      if (page.length < limit || added == 0) break;
    }

    return result;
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
  Future<Trip> copyTrip(String tripId, {String? title}) async {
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
  Future<Trip> createSuggestedTrip({
    required String title,
    required String city,
    required int dayCount,
    required int budgetLimitVnd,
    required List<TripActivity> activities,
  }) async {
    // Không có endpoint riêng cho lộ trình gợi ý: tạo chuyến bằng
    // `POST /trips` sẵn có rồi thêm từng hoạt động của gợi ý.
    final trip = await createTrip(
      title: title,
      destinations: [city],
      dayCount: dayCount,
      budgetLimitVnd: budgetLimitVnd,
    );
    final saved = <TripActivity>[];
    for (final activity in activities) {
      saved.add(await addActivity(trip.id, activity));
    }
    return trip.copyWith(activities: saved);
  }

  @override
  Future<Trip?> joinByCode(String code, String userName) async {
    final normalized = normalizeInviteCode(code);
    if (normalized.length < 4) return null;
    try {
      final res = await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.tripsJoinByCode,
        data: {'code': normalized},
      );

      final detail = res.data;
      if (detail == null) return null;

      final id = detail['id'] as String? ?? '';
      if (id.isEmpty) return null;

      final names = await _loadUserNames();
      final expenses = await _fetchAll(
        ApiConfig.personalExpenses,
        query: {'tripId': id},
      );

      return _mapApiTrip(detail, expenses, names);
    } on DioException catch (e) {
      // 409: người dùng đã là thành viên trip này -> lấy lại trip đó để mở ngay.
      if (e.response?.statusCode == 409) {
        final trips = await getTrips();
        for (final t in trips) {
          if (normalizeInviteCode(t.inviteCode) == normalized) {
            return t;
          }
        }
      }
      rethrow;
    }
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
        'date': _isoDate(expense.expenseDate ?? DateTime.now()),
        'splitWith': expense.splitUserIds.isNotEmpty
    ? expense.splitUserIds.toSet().toList()
    : [if (userId != null) userId!],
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
      splitUserIds: expense.splitUserIds,
      expenseDate: expense.expenseDate,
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

  // --- quản lý thành viên ---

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
  final uid = ref.watch(authProvider.select((s) => s.user?.id));
  if (EnvConfig.useMock) return MockTripRepository();

  return RemoteTripRepository(
    ref.watch(dioClientProvider),
    userId: uid,
    isCurrentAccount: () =>
        ref.mounted && ref.read(authProvider).user?.id == uid,
  );
});
