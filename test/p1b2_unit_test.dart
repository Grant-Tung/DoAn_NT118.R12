import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/events/data/events_models.dart';
import 'package:travelplanner/features/home/application/home_provider.dart';
import 'package:travelplanner/features/itinerary_export/data/itinerary_pdf.dart';
import 'package:travelplanner/features/saved_items/data/saved_items_models.dart';
import 'package:travelplanner/features/search/data/search_models.dart';
import 'package:travelplanner/features/stars/data/stars_models.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';

Trip _mockTrip({
  required DateTime start,
  required DateTime end,
  List<TripActivity> activities = const [],
}) => Trip(
  id: 't1',
  title: 'Hà Nội 3N2D',
  dateRangeLabel: '10/12 – 12/12',
  destinations: const ['Hà Nội'],
  dayCount: 3,
  budgetLimitVnd: 5000000,
  inviteCode: 'HN2026',
  activities: activities,
  expenses: const [],
  members: const [TripMember(id: 'u1', name: 'Tùng', role: 'owner')],
  notes: const [],
  memoryLabels: const [],
  startDate: start,
  endDate: end,
);

void main() {
  group('pickUpcomingTrip', () {
    test('ưu tiên chuyến đang diễn ra hơn chuyến sắp tới', () {
      final now = DateTime(2026, 12, 5, 10);
      final ongoing = _mockTrip(
        start: DateTime(2026, 12, 4),
        end: DateTime(2026, 12, 7),
      );
      final upcoming = _mockTrip(
        start: DateTime(2026, 12, 20),
        end: DateTime(2026, 12, 23),
      );
      // Đổi id để phân biệt.
      final result = pickUpcomingTrip([upcoming, ongoing], now);
      expect(result, same(ongoing));
    });

    test('chuyến đã kết thúc bị bỏ qua, chọn chuyến bắt đầu gần nhất', () {
      final now = DateTime(2026, 12, 5, 10);
      final past = _mockTrip(
        start: DateTime(2026, 11, 13),
        end: DateTime(2026, 11, 15),
      );
      final near = _mockTrip(
        start: DateTime(2026, 12, 20),
        end: DateTime(2026, 12, 23),
      );
      final far = _mockTrip(
        start: DateTime(2027, 1, 9),
        end: DateTime(2027, 1, 11),
      );
      expect(pickUpcomingTrip([far, past, near], now), same(near));
      expect(pickUpcomingTrip([past], now), isNull);
      expect(pickUpcomingTrip([], now), isNull);
    });
  });

  group('nextActivityToday', () {
    test('trả hoạt động tiếp theo trong ngày, bỏ qua hoạt động đã qua', () {
      final trip = _mockTrip(
        start: DateTime(2026, 12, 5),
        end: DateTime(2026, 12, 7),
        activities: const [
          TripActivity(
            id: 'a1',
            dayIndex: 1,
            time: '08:00',
            title: 'Ăn sáng',
            category: 'Ăn uống',
            costVnd: 50000,
          ),
          TripActivity(
            id: 'a2',
            dayIndex: 1,
            time: '14:00',
            title: 'Tham quan Văn Miếu',
            category: 'Tham quan',
            costVnd: 30000,
          ),
          TripActivity(
            id: 'a3',
            dayIndex: 2,
            time: '09:00',
            title: 'Đi Đà Lạt',
            category: 'Di chuyển',
            costVnd: 0,
          ),
        ],
      );
      final next = nextActivityToday(trip, DateTime(2026, 12, 5, 10, 30));
      expect(next?.id, 'a2');
      // Hôm nay không nằm trong trip -> null.
      expect(nextActivityToday(trip, DateTime(2026, 12, 9, 10)), isNull);
    });
  });

  group('P1-B2 models chịu được field thiếu/null', () {
    test('StarWallet + StarTransaction parse tối thiểu', () {
      final wallet = StarWallet.fromJson(const {'balance': 12});
      expect(wallet.balance, 12);
      expect(wallet.transactions, isEmpty);
      final tx = StarTransaction.fromJson(const {'amount': -10});
      expect(tx.id, '');
      expect(tx.reasonLabel, 'Giao dịch sao');
      final tx2 = StarTransaction.fromJson(
        const {'id': 'x', 'amount': 5, 'reason': 'checkin'},
      );
      expect(tx2.reasonLabel, 'Check-in');
    });

    test('EventItem + MeetupItem parse tối thiểu', () {
      final event = EventItem.fromJson(const {'title': 'Chạy bộ'});
      expect(event.title, 'Chạy bộ');
      expect(event.city, '');
      final meetup = MeetupItem.fromJson(
        const {'title': 'Cà phê', 'lat': 21.0, 'lng': 105.8},
      );
      expect(meetup.lat, 21.0);
      expect(meetup.distanceKm, isNull);
    });

    test('SearchResults parse tối thiểu', () {
      final r = SearchResults.fromJson(const {
        'places': [
          {'id': 'p1', 'name': 'Hồ Gươm'},
        ],
        'users': [
          {'id': 'u1', 'name': 'Kim', 'username': 'kimdidau'},
        ],
      });
      expect(r.places.length, 1);
      expect(r.posts, isEmpty);
      expect(r.users.first.username, 'kimdidau');
    });

    test('SavedCategory + SavedPlaceEntry parse tối thiểu', () {
      final cat = SavedCategory.fromJson(const {'name': 'Muốn đi'});
      expect(cat.id, '');
      final entry = SavedPlaceEntry.fromJson(const {'placeId': 'p_hanoi_1'});
      expect(entry.categoryId, isNull);
      final overview = SavedOverview.fromJson(const {'total': 3});
      expect(overview.total, 3);
      expect(overview.byCategory, isEmpty);
    });
  });

  test('buildItineraryPdf sinh bytes PDF không rỗng', () async {
    final trip = _mockTrip(
      start: DateTime(2026, 12, 10),
      end: DateTime(2026, 12, 12),
      activities: const [
        TripActivity(
          id: 'a1',
          dayIndex: 1,
          time: '09:00',
          title: 'Tham quan Hồ Gươm',
          category: 'Tham quan',
          costVnd: 0,
        ),
      ],
    );
    final bytes = await buildItineraryPdf(trip);
    expect(bytes.isNotEmpty, isTrue);
    // Header PDF chuẩn.
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
