import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'trip_models.dart';

abstract interface class TripRepository {
  Future<List<Trip>> getTrips();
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
            amountVnd: 4130000,
            paidBy: 'Linh',
            dateLabel: '15/11/2026',
            splitWith: ['Kim', 'Minh Anh', 'Linh'],
          ),
        ],
        members: [
          TripMember(id: 'm1', name: 'Kim (Chủ trip)', role: 'owner'),
          TripMember(id: 'm2', name: 'Minh Anh', role: 'editor'),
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
      ),
    ];
  }

  @override
  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  }) async => Trip(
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
  );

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
    totalExpenseVnd: 9868000,
    settlements: [
      SettlementItem(
        from: 'Minh Anh',
        to: 'Kim',
        amountVnd: 822000,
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
}

class RemoteTripRepository implements TripRepository {
  RemoteTripRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<Trip>> getTrips() async {
    final res = await _dioClient.dio.get<List<dynamic>>(ApiConfig.trips);
    return (res.data ?? const [])
        .map((e) => Trip.fromJson(e as Map<String, dynamic>))
        .toList();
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
        'destinations': destinations,
        'dayCount': dayCount,
        'budgetLimitVnd': budgetLimitVnd,
        if (startDate != null) 'startDate': startDate.toIso8601String(),
        if (endDate != null) 'endDate': endDate.toIso8601String(),
      },
    );
    return Trip.fromJson(res.data ?? const {});
  }

  @override
  Future<Trip?> joinByCode(String code, String userName) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.tripsJoinByCode,
      data: {'code': code.trim()},
    );
    return Trip.fromJson(res.data ?? const {});
  }

  @override
  Future<TripActivity> addActivity(String tripId, TripActivity activity) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/activities',
      data: {
        'dayIndex': activity.dayIndex,
        'time': activity.time,
        'title': activity.title,
        'category': activity.category,
        'costVnd': activity.costVnd,
        'distanceKm': activity.distanceKm,
      },
    );
    return TripActivity.fromJson(res.data ?? const {});
  }

  @override
  Future<TripExpense> addExpense(String tripId, TripExpense expense) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/expenses',
      data: {
        'title': expense.title,
        'category': expense.category,
        'amountVnd': expense.amountVnd,
        'paidBy': expense.paidBy,
        'dateLabel': expense.dateLabel,
        'splitWith': expense.splitWith,
      },
    );
    return TripExpense.fromJson(res.data ?? const {});
  }

  @override
  Future<TripNote> addNote(
    String tripId,
    String text, {
    bool isTodo = false,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/notes',
      data: {'text': text, 'isTodo': isTodo},
    );
    return TripNote.fromJson(res.data ?? const {});
  }

  @override
  Future<bool> toggleNote(
    String tripId,
    String noteId,
    bool currentDone,
  ) async {
    final res = await _dioClient.dio.patch<Map<String, dynamic>>(
      '${ApiConfig.trips}/$tripId/notes/$noteId',
    );
    return res.data?['done'] as bool? ?? !currentDone;
  }

  @override
  Future<WalletSummary> getWallet() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(ApiConfig.wallet);
    return WalletSummary.fromJson(res.data ?? const {});
  }

  @override
  Future<List<String>> generateAiTrip({
    required String destination,
    required int days,
    required String style,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.aiTripStream,
      data: {'destination': destination, 'days': days, 'style': style},
    );
    return (res.data?['steps'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
  }
}

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  if (EnvConfig.useMock) return MockTripRepository();
  return RemoteTripRepository(ref.watch(dioClientProvider));
});
