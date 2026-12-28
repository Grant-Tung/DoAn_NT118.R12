import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_lookback/data/lookback_models.dart';
import 'package:travelplanner/features/trip_lookback/presentation/lookback_detail_screen.dart';
import 'package:travelplanner/features/trip_lookback/presentation/lookback_screen.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_repository.dart';

/// Test trip_lookback (lọc trip đã qua + tóm tắt + màn
/// chi tiết) và C6 (payload DOCX gửi lên server + Mock trả null).

Trip _trip({
  String id = 't1',
  String title = 'Huế 3N2D 2026',
  DateTime? startDate,
  DateTime? endDate,
  int dayCount = 3,
  List<TripExpense> expenses = const [],
  List<String> destinations = const ['Huế'],
  List<String> galleryImages = const [],
  List<String> memoryLabels = const [],
  List<TripNote> notes = const [],
  List<TripMember> members = const [],
}) => Trip(
  id: id,
  title: title,
  dateRangeLabel: '13.11 → 15.11.2026',
  destinations: destinations,
  dayCount: dayCount,
  budgetLimitVnd: 10000000,
  inviteCode: 'X',
  activities: const [],
  expenses: expenses,
  members: members,
  notes: notes,
  memoryLabels: memoryLabels,
  galleryImages: galleryImages,
  startDate: startDate,
  endDate: endDate,
);

class _StubTripNotifier extends TripNotifier {
  _StubTripNotifier(this._trips);
  final List<Trip> _trips;
  @override
  List<Trip> build() => _trips;
}

Future<void> _pumpLookback(
  WidgetTester tester,
  List<Trip> trips, {
  Widget? child,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tripListProvider.overrideWith(() => _StubTripNotifier(trips)),
        tripListLoadingProvider.overrideWith(
          () => TripListLoadingNotifier(false),
        ),
      ],
      child: MaterialApp(home: child ?? const LookbackScreen()),
    ),
  );
  await tester.pump();
}

void main() {
  final now = DateTime(2026, 12, 6);

  group('lọc trip đã qua (pure)', () {
    test('endDate trong quá khứ → past; đang diễn ra/sắp tới → không', () {
      final past = _trip(
        startDate: DateTime(2026, 11, 13),
        endDate: DateTime(2026, 11, 15),
      );
      final ongoing = _trip(
        id: 't2',
        startDate: DateTime(2026, 12, 5),
        endDate: DateTime(2026, 12, 8),
      );
      final future = _trip(
        id: 't3',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 23),
      );
      expect(isPastTrip(past, now: now), isTrue);
      expect(isPastTrip(ongoing, now: now), isFalse);
      expect(isPastTrip(future, now: now), isFalse);
      expect(isPastTrip(_trip(), now: now), isFalse); // không có ngày
    });

    test('thiếu endDate thì suy ra từ startDate + dayCount - 1', () {
      final t = _trip(startDate: DateTime(2026, 11, 13), dayCount: 3);
      expect(lookbackEndDate(t), DateTime(2026, 11, 15));
      expect(isPastTrip(t, now: now), isTrue);
      final t2 = _trip(startDate: DateTime(2026, 12, 5), dayCount: 3);
      expect(lookbackEndDate(t2), DateTime(2026, 12, 7));
      expect(isPastTrip(t2, now: now), isFalse);
    });

    test('pastTrips xếp mới nhất trước, chỉ giữ trip đã qua', () {
      final old = _trip(
        id: 'old',
        startDate: DateTime(2026, 10, 1),
        endDate: DateTime(2026, 10, 3),
      );
      final recent = _trip(
        id: 'recent',
        startDate: DateTime(2026, 11, 13),
        endDate: DateTime(2026, 11, 15),
      );
      final future = _trip(
        id: 'future',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 23),
      );
      final ids = pastTrips(
        [old, future, recent],
        now: now,
      ).map((t) => t.id).toList();
      expect(ids, ['recent', 'old']);
    });

    test('expenseByCategory cộng đúng theo nhóm', () {
      final t = _trip(
        expenses: [
          TripExpense(
            id: 'e1',
            title: 'Ăn sáng',
            category: 'Ăn uống',
            amountVnd: 150000,
            paidBy: 'tung',
            dateLabel: '13.11',
            splitWith: const [],
          ),
          TripExpense(
            id: 'e2',
            title: 'Ăn trưa',
            category: 'Ăn uống',
            amountVnd: 200000,
            paidBy: 'tung',
            dateLabel: '13.11',
            splitWith: const [],
          ),
          TripExpense(
            id: 'e3',
            title: 'Vé thuyền',
            category: 'Hoạt động',
            amountVnd: 364000,
            paidBy: 'kimdidau',
            dateLabel: '13.11',
            splitWith: const [],
          ),
        ],
      );
      expect(
        expenseByCategory(t),
        {'Ăn uống': 350000, 'Hoạt động': 364000},
      );
      expect(t.totalExpenseVnd, 714000);
    });
  });

  group('màn danh sách + chi tiết (widget)', () {
    testWidgets('chỉ hiện trip đã qua, không hiện trip sắp tới', (
      tester,
    ) async {
      final past = _trip(title: 'Huế 3N2D 2026');
      // Ngày tương lai tương đối so với hôm nay: mốc cố định
      // 20–23/12/2026 đã qua nên trip bị coi là đã qua.
      final futureStart = DateTime.now().add(const Duration(days: 30));
      final future = _trip(
        id: 't3',
        title: 'Đà Lạt sắp tới',
        startDate: futureStart,
        endDate: futureStart.add(const Duration(days: 3)),
      );
      await _pumpLookback(
        tester,
        [
          _trip(
            startDate: DateTime(2026, 11, 13),
            endDate: DateTime(2026, 11, 15),
          ),
          future,
        ],
      );
      expect(find.text('Huế 3N2D 2026'), findsOneWidget);
      expect(find.text('Đà Lạt sắp tới'), findsNothing);
      expect(find.text('3 ngày'), findsOneWidget);
      expect(past.totalExpenseVnd, 0);
    });

    testWidgets('chưa có trip đã qua → empty state AppEmptyState', (
      tester,
    ) async {
      final futureStart = DateTime.now().add(const Duration(days: 30));
      await _pumpLookback(tester, [
        _trip(
          id: 't3',
          title: 'Đà Lạt sắp tới',
          startDate: futureStart,
          endDate: futureStart.add(const Duration(days: 3)),
        ),
      ]);
      expect(find.text('Chưa có chuyến đi nào đã qua'), findsOneWidget);
    });

    testWidgets('chi tiết: tóm tắt + chi theo nhóm + ghi chú sao', (
      tester,
    ) async {
      final trip = _trip(
        startDate: DateTime(2026, 11, 13),
        endDate: DateTime(2026, 11, 15),
        destinations: ['Chùa Thiên Mụ', 'Đại Nội Huế'],
        expenses: [
          TripExpense(
            id: 'e1',
            title: 'Ăn sáng',
            category: 'Ăn uống',
            amountVnd: 150000,
            paidBy: 'tung',
            dateLabel: '13.11',
            splitWith: const [],
          ),
        ],
        memoryLabels: ['Hoàng hôn sông Hương'],
        members: [
          TripMember(id: 'u1', name: 'tung', role: 'owner'),
          TripMember(id: 'u2', name: 'kimdidau', role: 'editor'),
        ],
      );
      await _pumpLookback(
        tester,
        [trip],
        child: const LookbackDetailScreen(tripId: 't1'),
      );
      expect(find.text('Huế 3N2D 2026'), findsOneWidget);
      expect(find.text('Chùa Thiên Mụ'), findsOneWidget);
      expect(find.text('150.000đ'), findsWidgets);
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump();
      expect(find.textContaining('Hoàng hôn sông Hương'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // 2 thành viên
      // Không bịa sao: ghi rõ chưa có dữ liệu sao theo trip.
      expect(find.textContaining('Sao đã nhận: chưa có dữ liệu'), findsOneWidget);
      // Nút chia sẻ lại trip có mặt.
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
    });

    testWidgets('chi tiết id lạ → màn không tìm thấy', (tester) async {
      await _pumpLookback(
        tester,
        [
          _trip(
            startDate: DateTime(2026, 11, 13),
            endDate: DateTime(2026, 11, 15),
          ),
        ],
        child: const LookbackDetailScreen(tripId: 'khong-co'),
      );
      expect(find.textContaining('Không tìm thấy chuyến đi này'), findsOneWidget);
    });
  });

  group('DOCX export (Flutter)', () {
    test('exportDocxPayload map đúng dữ liệu trip', () {
      final trip = _trip(
        destinations: ['Chùa Thiên Mụ'],
        expenses: [
          TripExpense(
            id: 'e1',
            title: 'Ăn sáng',
            category: 'Ăn uống',
            amountVnd: 150000,
            paidBy: 'tung',
            dateLabel: '13.11',
            splitWith: const [],
          ),
        ],
        notes: [TripNote(id: 'n1', text: 'Đi sớm')],
        memoryLabels: ['Hoàng hôn'],
      );
      final payload = exportDocxPayload(trip);
      expect(payload['title'], 'Huế 3N2D 2026');
      expect(payload['destinations'], ['Chùa Thiên Mụ']);
      expect(payload['notes'], ['Đi sớm']);
      expect(payload['memories'], ['Hoàng hôn']);
      expect(payload['expenses'], [
        {
          'title': 'Ăn sáng',
          'category': 'Ăn uống',
          'amountVnd': 150000,
          'paidBy': 'tung',
          'dateLabel': '13.11',
        },
      ]);
    });

    test('Mock không có server → exportDocx trả null (UI báo chưa khả dụng)',
        () async {
      final repo = MockTravelBookRepository();
      expect(await repo.exportDocx(_trip()), isNull);
    });
  });
}
