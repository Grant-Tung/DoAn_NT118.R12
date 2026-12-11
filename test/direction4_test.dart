import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:latlong2/latlong.dart';
import 'package:travelplanner/features/budget/data/settlement_models.dart';
import 'package:travelplanner/features/budget/data/settlement_repository.dart';
import 'package:travelplanner/features/checkin/application/checkin_location.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/routes/data/route_repository.dart';
import 'package:travelplanner/features/routes/presentation/day_route_overlay.dart';
import 'package:travelplanner/features/travel_book/application/travel_book_provider.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_models.dart';
import 'package:travelplanner/features/travel_book/data/travel_book_repository.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Test hướng 4 (rà soát tồn đọng: clone-trip,
/// public trip detail, feed events section, GPS check-in,
/// travel book list-pages, DayRouteOverlay, đổi tiền ví.
void main() {
  // Feed/Chat nay đọc bài + tin local từ SharedPreferences (Task 9).
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('buildCloneRequestBody', () {
    const detail = {
      'title': 'Huế 3N2D',
      'startDate': '2026-11-13',
      'endDate': '2026-11-15',
      'budgetMinor': 986810400,
      'currency': 'VND',
      'destinations': [
        {
          'placeId': 'p1',
          'name': 'Đại Nội',
          'dayIndex': 1,
          'orderIndex': 0,
          'startTime': '08:00',
          'priceMinor': 20000000,
          'note': 'Mua vé trước',
          'extraField': 'bỏ qua',
        },
        {'name': 'Chợ Đông Ba', 'dayIndex': 1, 'orderIndex': 1},
      ],
    };

    test('giữ placeId/dates/budget, mặc định title + private', () {
      final body = buildCloneRequestBody(detail);
      expect(body['title'], 'Bản sao của Huế 3N2D');
      expect(body['visibility'], 'private');
      expect(body['startDate'], '2026-11-13');
      expect(body['endDate'], '2026-11-15');
      expect(body['budgetMinor'], 986810400);
      expect(body['currency'], 'VND');
      final dests = body['destinations'] as List;
      expect(dests, hasLength(2));
      expect(dests[0]['placeId'], 'p1');
      expect(dests[0]['startTime'], '08:00');
      expect(dests[0]['priceMinor'], 20000000);
      expect(dests[0]['note'], 'Mua vé trước');
      expect(dests[0].containsKey('extraField'), isFalse);
      expect(dests[1].containsKey('placeId'), isFalse);
      expect(dests[1]['dayIndex'], 1);
    });

    test('title tùy chỉnh được dùng, title rỗng thì dùng mặc định', () {
      expect(
        buildCloneRequestBody(detail, title: 'Huế cùng nhóm')['title'],
        'Huế cùng nhóm',
      );
      expect(
        buildCloneRequestBody(detail, title: '   ')['title'],
        'Bản sao của Huế 3N2D',
      );
    });

    test('thiếu field thì dùng mặc định an toàn', () {
      final body = buildCloneRequestBody(const {});
      expect(body['title'], 'Bản sao của Chuyến đi');
      expect(body['currency'], 'VND');
      expect(body['visibility'], 'private');
      expect(body['destinations'], isEmpty);
    });
  });

  group('MockTripRepository: getPublicTrip + cloneTrip', () {
    test('trip Huế tìm thấy, id lạ → null', () async {
      final repo = MockTripRepository();
      final hue = await repo.getPublicTrip('trip_hue_2026');
      expect(hue?.title, 'Huế 3N2D 2026');
      expect(await repo.getPublicTrip('khong-co'), isNull);
    });

    test('clone giữ lịch trình gốc + title mặc định', () async {
      final repo = MockTripRepository();
      final orig = await repo.getPublicTrip('trip_hue_2026');
      final clone = await repo.cloneTrip('trip_hue_2026');
      expect(clone.title, 'Bản sao của Huế 3N2D 2026');
      expect(clone.id, isNot(orig!.id));
      expect(clone.activities, hasLength(orig.activities.length));
      final named = await repo.cloneTrip(
        'trip_hue_2026',
        title: 'Huế cùng nhóm',
      );
      expect(named.title, 'Huế cùng nhóm');
    });
  });

  group('publicTripProvider', () {
    test('trip Huế có dữ liệu, id lạ → null', () async {
      final container = ProviderContainer(
        overrides: [
          tripRepositoryProvider.overrideWithValue(MockTripRepository()),
        ],
      );
      addTearDown(container.dispose);
      final hue = await container.read(
        publicTripProvider('trip_hue_2026').future,
      );
      expect(hue?.title, 'Huế 3N2D 2026');
      final missing = await container.read(
        publicTripProvider('khong-co').future,
      );
      expect(missing, isNull);
    });
  });

  group('FeedEvent', () {
    test('fromJson chịu thiếu field, dateLabel đủ ngày/giờ/thành phố', () {
      final e = FeedEvent.fromJson({
        'id': 'e1',
        'title': 'Lễ hội Đèn lồng',
        'city': 'Hội An',
        'startTime': '2026-12-25T18:00:00Z',
      });
      expect(e.dateLabel, '25/12 · 18:00 · Hội An');
      expect(FeedEvent.fromJson({}).dateLabel, '');
      expect(
        FeedEvent.fromJson({'id': 'e2', 'city': 'Huế'}).dateLabel,
        'Huế',
      );
    });

    test('mock trả 2 sự kiện mẫu có dateLabel', () async {
      final events = await MockFeedRepository().getFeedEvents();
      expect(events, hasLength(2));
      expect(events.first.dateLabel, contains('Hội An'));
    });
  });

  group('Feed events section (widget)', () {
    Future<void> pumpFeed(WidgetTester tester, FeedRepository repo) async {
      final container = ProviderContainer(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const FeedScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      // Đẩy thêm 500ms để mọi timer `FadeSlideIn` (delay tối đa 240ms)
      // của các PostCard vừa rebuild sau khi `loadFeedEvents()` xong
      // đều chạy hết — nếu không test kết thúc khi timer còn pending thì
      // flutter_test báo lỗi invariant "A Timer is still pending".
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('có events → section "Sự kiện sắp tới" hiện', (
      tester,
    ) async {
      await pumpFeed(tester, MockFeedRepository());
      expect(find.text('Sự kiện sắp tới'), findsOneWidget);
      expect(
        find.text('Lễ hội Đèn lồng Quốc tế Hội An 2026'),
        findsOneWidget,
      );
    });

    testWidgets('không events → không có section', (tester) async {
      await pumpFeed(tester, _NoEventsFeedRepository());
      expect(find.text('Sự kiện sắp tới'), findsNothing);
    });
  });

  group('GPS check-in', () {
    test('haversine: cùng điểm = 0, Hà Nội → TP.HCM ~1100-1200km', () {
      expect(haversineMeters(21.0, 105.8, 21.0, 105.8), 0);
      final d = haversineMeters(21.0285, 105.8542, 10.7769, 106.7009);
      expect(d, greaterThan(1100000));
      expect(d, lessThan(1200000));
    });

    test('bán kính 500m: 499m trong, 501m ngoài', () {
      const lat = 21.0285;
      const lng = 105.8542;
      // 1° vĩ độ ≈ 111.195m.
      expect(
        isWithinCheckinRadius(
          userLat: lat,
          userLng: lng,
          placeLat: lat + 499 / 111195,
          placeLng: lng,
        ),
        isTrue,
      );
      expect(
        isWithinCheckinRadius(
          userLat: lat,
          userLng: lng,
          placeLat: lat + 501 / 111195,
          placeLng: lng,
        ),
        isFalse,
      );
      expect(kCheckinVerifyRadiusM, 500.0);
    });

    test('formatCheckinDistance', () {
      expect(formatCheckinDistance(120), 'cách ~120m');
      expect(formatCheckinDistance(1500), 'cách ~1,5km');
      expect(formatCheckinDistance(2000), 'cách ~2km');
    });
  });

  group('Travel book listPages', () {
    test('mock: rỗng → tạo 2 trang → trả đúng thứ tự', () async {
      final repo = MockTravelBookRepository();
      expect(await repo.listPages(), isEmpty);
      final p1 = await repo.createPage(
        const TravelBookPage(
          id: '',
          bookId: 'b1',
          layout: 'cover',
          slots: [],
        ),
      );
      final p2 = await repo.createPage(
        const TravelBookPage(
          id: '',
          bookId: 'b1',
          layout: 'day',
          slots: [],
        ),
      );
      final pages = await repo.listPages();
      expect(pages, hasLength(2));
      expect(pages[0].id, p1.id);
      expect(pages[1].id, p2.id);
    });

    test('provider load đồng bộ pages từ repo', () async {
      final repo = MockTravelBookRepository();
      await repo.createPage(
        const TravelBookPage(
          id: '',
          bookId: 'b1',
          layout: 'cover',
          slots: [],
        ),
      );
      final container = ProviderContainer(
        overrides: [travelBookRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      // build() tự gọi load() qua microtask — KHÔNG gọi load() thêm
      // (2 lần load song song + dispose giữa chừng từng gây lỗi
      // "Ref used after dispose" trong test này). Chờ load tự chạy xong.
      container.read(travelBookProvider);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(container.read(travelBookProvider).pages, hasLength(1));
    });
  });

  group('DayRoute', () {
    test('orderedStops: chỉ điểm có tọa độ, xếp theo orderIndex', () {
      const route = DayRoute(
        tripId: 't1',
        day: 1,
        stops: [
          RouteStop(
            id: 's2',
            tripId: 't1',
            name: 'B',
            dayIndex: 1,
            orderIndex: 2,
            lat: 16.0,
            lng: 108.0,
          ),
          RouteStop(
            id: 's0',
            tripId: 't1',
            name: 'Không tọa độ',
            dayIndex: 1,
            orderIndex: 0,
          ),
          RouteStop(
            id: 's1',
            tripId: 't1',
            name: 'A',
            dayIndex: 1,
            orderIndex: 1,
            lat: 15.0,
            lng: 107.0,
          ),
        ],
      );
      final ordered = route.orderedStops;
      expect(ordered.map((s) => s.id).toList(), ['s1', 's2']);
    });

    testWidgets('overlay: ≥2 điểm → vẽ polyline, <2 → rỗng', (
      tester,
    ) async {
      const two = DayRoute(
        tripId: 't1',
        day: 1,
        stops: [
          RouteStop(
            id: 's1',
            tripId: 't1',
            name: 'A',
            dayIndex: 1,
            orderIndex: 0,
            lat: 15.0,
            lng: 107.0,
          ),
          RouteStop(
            id: 's2',
            tripId: 't1',
            name: 'B',
            dayIndex: 1,
            orderIndex: 1,
            lat: 16.0,
            lng: 108.0,
          ),
        ],
      );
      // PolylineLayer/MarkerLayer cần FlutterMap ancestor — bơm cả bản đồ.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(15.5, 107.5),
                initialZoom: 6,
              ),
              children: const [DayRouteOverlay(route: two)],
            ),
          ),
        ),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(
        find.text('Lộ trình nối thẳng các điểm (chưa có đường đi thật)'),
        findsOneWidget,
      );

      const one = DayRoute(
        tripId: 't1',
        day: 1,
        stops: [
          RouteStop(
            id: 's1',
            tripId: 't1',
            name: 'A',
            dayIndex: 1,
            orderIndex: 0,
            lat: 15.0,
            lng: 107.0,
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(15.5, 107.5),
                initialZoom: 6,
              ),
              children: const [DayRouteOverlay(route: one)],
            ),
          ),
        ),
      );
      expect(find.text('1'), findsNothing);
    });
  });

  group('WalletConverted (đổi tiền)', () {
    test('fromJson camelCase + snake_case, display + rateLabel', () {
      final c = WalletConverted.fromJson({
        'currency': 'USD',
        'totalVnd': 9868104,
        'convertedAmount': 394.72416,
        'rate': 25000.0,
      });
      expect(c.display, '394,72 USD');
      expect(c.rateLabel, '1 USD = 25.000đ');
      final snake = WalletConverted.fromJson({
        'currency': 'JPY',
        'total_vnd': 9868104,
        'converted_amount': 58047.67,
        'rate': 170.0,
      });
      expect(snake.display, '58.048 JPY');
      expect(snake.rateLabel, '1 JPY = 170đ');
    });

    test('mock repo quy đổi đúng bảng tỷ giá mock', () async {
      final repo = MockSettlementRepository();
      final usd = await repo.getWalletConverted('USD');
      expect(usd.currency, 'USD');
      expect(usd.totalVnd, 9868104);
      expect(usd.convertedAmount, closeTo(9868104 / 25000, 0.001));
      expect((await repo.getWalletConverted('EUR')).rate, 27000.0);
    });
  });
}

/// Feed repo không có events nhưng vẫn có bài mock — để kiểm chứng
/// section "Sự kiện sắp tới" ẩn khi không có sự kiện.
class _NoEventsFeedRepository extends MockFeedRepository {
  @override
  Future<List<FeedEvent>> getFeedEvents() async => const [];
}
