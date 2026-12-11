import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/config/env_config.dart';
import 'package:travelplanner/core/files/file_upload_repository.dart';
import 'package:travelplanner/core/realtime/trip_realtime_client.dart';
import 'package:travelplanner/features/assistant/data/assistant_repository.dart';
import 'package:travelplanner/features/checkins/data/my_checkins_repository.dart';
import 'package:travelplanner/features/explore/data/location_images_repository.dart';
import 'package:travelplanner/features/explore/data/review_repository.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_chat_repository.dart';
import 'package:travelplanner/features/marketplace/data/public_catalog_repository.dart';
import 'package:travelplanner/features/notifications/data/device_models.dart';
import 'package:travelplanner/features/notifications/data/device_repository.dart';
import 'package:travelplanner/features/passport/data/passport_models.dart';
import 'package:travelplanner/features/passport/data/passport_repository.dart';
import 'package:travelplanner/features/routes/data/route_repository.dart';
import 'package:travelplanner/features/trips/data/public_trips_repository.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  group('§7.1 devices', () {
    test('DeviceInfo parse chịu thiếu field', () {
      final d = DeviceInfo.fromJson({'id': 'd1'});
      expect(d.id, 'd1');
      expect(d.platform, 'android');
      expect(d.fcmToken, '');
    });

    test('MockDeviceRepository đăng ký trùng token -> trả bản ghi cũ', () async {
      final repo = MockDeviceRepository();
      final first = await repo.registerDevice(fcmToken: 'tok1');
      final second = await repo.registerDevice(fcmToken: 'tok1');
      expect(second.id, first.id);
      expect((await repo.listRegisteredDevices()).length, 1);
      await repo.unregisterDevice(first.id);
      expect(await repo.listRegisteredDevices(), isEmpty);
    });
  });

  group('§7.1 location-images', () {
    test('LocationImage parse URL server dạng /uploads/...', () {
      final img = LocationImage.fromJson({
        'id': 'li1',
        'placeId': 'p1',
        'url': '/uploads/places/abc.jpg',
        'userId': 'u1',
      });
      expect(img.url, '/uploads/places/abc.jpg');
      expect(img.placeId, 'p1');
    });

    test('MockLocationImagesRepository lọc theo placeId', () async {
      final repo = MockLocationImagesRepository();
      await repo.uploadLocationImage(
        placeId: 'p1',
        file: XFile('/tmp/a.jpg', name: 'a.jpg'),
      );
      await repo.uploadLocationImage(
        placeId: 'p2',
        file: XFile('/tmp/b.jpg', name: 'b.jpg'),
      );
      expect((await repo.listLocationImages(placeId: 'p1')).length, 1);
      expect((await repo.listLocationImages()).length, 2);
    });
  });

  group('§7.1 passport', () {
    test('Passport parse: số liệu từ server, KHÔNG bịa 18/34', () {
      final p = Passport.fromJson({
        'visitedWards': ['Hàng Trống'],
        'provinces': ['Hà Nội', 'Huế'],
        'stamps': 5,
      });
      expect(p.provinces.length, 2);
      expect(p.stamps, 5);
      // Rỗng -> 0, không fallback số marketing cũ.
      expect(const Passport().stamps, 0);
      expect(const Passport().provinces, isEmpty);
    });

    test('PassportTimelineItem displayName ưu tiên tên địa điểm', () {
      const item = PassportTimelineItem(
        ward: 'Hàng Trống',
        province: 'Hà Nội',
        placeName: 'Hồ Hoàn Kiếm',
      );
      expect(item.displayName, 'Hồ Hoàn Kiếm');
      expect(
        const PassportTimelineItem(province: 'Huế').displayName,
        'Huế',
      );
    });

    test('PassportMapPoint hasCoords chỉ khi đủ lat+lng', () {
      expect(const PassportMapPoint(lat: 21.0, lng: 105.8).hasCoords, isTrue);
      expect(const PassportMapPoint(lat: 21.0).hasCoords, isFalse);
    });

    test('MockPassportRepository trả dữ liệu demo Công Tùng (Task 11)',
        () async {
      final repo = MockPassportRepository();
      // 14 tỉnh (5 Bắc + 6 Trung + 3 Nam), 12 tem — khớp Profile.
      expect((await repo.getMyPassport()).stamps, 12);
      expect(await repo.getTimeline(), isNotEmpty);
      expect((await repo.getMapPoints()).length, 14);
      expect(await repo.getLocationsMap(), isNotEmpty);
    });
  });

  group('§7.1 routes/day', () {
    test('DayRoute parse + orderedStops xếp theo orderIndex', () {
      final route = DayRoute.fromJson({
        'tripId': 't1',
        'day': 2,
        'stops': [
          {
            'id': 's2',
            'tripId': 't1',
            'name': 'B',
            'dayIndex': 2,
            'orderIndex': 1,
            'lat': 16.5,
            'lng': 107.6,
          },
          {
            'id': 's1',
            'tripId': 't1',
            'name': 'A',
            'dayIndex': 2,
            'orderIndex': 0,
            'lat': 16.4,
            'lng': 107.5,
          },
          {
            'id': 's3',
            'tripId': 't1',
            'name': 'C không tọa độ',
            'dayIndex': 2,
            'orderIndex': 2,
          },
        ],
        // Backend chưa có routing thật -> polyline luôn [].
        'polyline': [],
      });
      expect(route.stops.length, 3);
      expect(route.polyline, isEmpty);
      final ordered = route.orderedStops;
      expect(ordered.length, 2); // điểm không tọa độ bị loại khỏi overlay
      expect(ordered.map((s) => s.name).toList(), ['A', 'B']);
    });

    test('MockRouteRepository trả route rỗng đúng tripId/day', () async {
      final route = await MockRouteRepository().getDayRoute(
        tripId: 't9',
        day: 3,
      );
      expect(route.tripId, 't9');
      expect(route.day, 3);
      expect(route.stops, isEmpty);
    });
  });

  group('§7.1 ws realtime', () {
    test('TripRealtimeMessage parse pong / echo / rác', () {
      expect(
        TripRealtimeMessage.fromJson('{"type":"pong"}').type,
        'pong',
      );
      final echo = TripRealtimeMessage.fromJson(
        '{"type":"echo","data":{"type":"ping"}}',
      );
      expect(echo.type, 'echo');
      expect((echo.data as Map)['type'], 'ping');
      expect(TripRealtimeMessage.fromJson('không phải json').type, 'unknown');
    });

    test('wsUri: chưa có base URL -> null; có base URL -> ws(s) + /v1/api/ws', () {
      final uri = TripRealtimeClient.wsUri(token: 'tok123');
      if (EnvConfig.apiBaseUrl.isEmpty) {
        expect(uri, isNull);
      } else {
        expect(uri!.scheme, anyOf('ws', 'wss'));
        expect(uri.path, endsWith('/v1/api/ws'));
        expect(uri.queryParameters['token'], 'tok123');
      }
    });
  });

  group('§7.2 feed', () {
    test('FeedEvent parse chịu thiếu field', () {
      expect(FeedEvent.fromJson({}).id, '');
      expect(FeedEvent.fromJson({'id': 'e1', 'title': 'Lễ hội'}).title, 'Lễ hội');
    });

    test(
        'MockFeedRepository: events mẫu 2 sự kiện, feedback/impressions không lỗi',
        () async {
      final repo = MockFeedRepository();
      final events = await repo.getFeedEvents();
      expect(events, hasLength(2));
      expect(events.first.title, 'Lễ hội Đèn lồng Quốc tế Hội An 2026');
      expect(events.first.city, 'Hội An');
      expect(events.first.dateLabel, '25/12 · 18:00 · Hội An');
      await repo.sendFeedback(contentId: 'p1', action: 'hide');
      await repo.recordImpressions(['p1', 'p2']);
    });
  });

  group('§7.2 checkins/mine + reviews/feed', () {
    test('MyCheckin parse đúng shape CheckinOut', () {
      final c = MyCheckin.fromJson({
        'id': 'c1',
        'userId': 'u1',
        'placeId': 'p1',
        'caption': 'Đẹp quá',
        'photoUrls': ['/uploads/a.jpg'],
        'locationVerified': true,
        'starsAwarded': 10,
        'likeCount': 3,
      });
      expect(c.caption, 'Đẹp quá');
      expect(c.locationVerified, isTrue);
      expect(c.starsAwarded, 10);
      expect(c.photoUrls, ['/uploads/a.jpg']);
    });

    test('MockMyCheckinsRepository trả rỗng', () async {
      expect(await MockMyCheckinsRepository().getMyCheckins(), isEmpty);
    });

    test('MockReviewRepository getReviewFeed trả mock có sẵn', () async {
      final feed = await MockReviewRepository().getReviewFeed();
      expect(feed, isNotEmpty);
      expect(feed.first.authorName, isNotEmpty);
    });
  });

  group('§7.2 public catalog + trips', () {
    test('PublicHotel parse chịu snake_case price_minor', () {
      final h = PublicHotel.fromJson({
        'id': 'h1',
        'name': 'Khách sạn A',
        'city': 'Huế',
        'price_minor': 1200000,
      });
      expect(h.priceMinor, 1200000);
      expect(h.city, 'Huế');
    });

    test('PublicTripSummary parse chịu thiếu field', () {
      final t = PublicTripSummary.fromJson({'id': 't1', 'title': 'Huế 3N2D'});
      expect(t.title, 'Huế 3N2D');
      expect(t.coverImageUrl, isNull);
    });

    test('MockPublicTripsRepository trả rỗng', () async {
      final repo = MockPublicTripsRepository();
      expect(await repo.searchPublicTrips('Huế'), isEmpty);
      expect(await repo.getFollowingTrips(), isEmpty);
    });
  });

  group('§7.2 assistant + marketplace-chat + files', () {
    test('AssistantConversation parse', () {
      final c = AssistantConversation.fromJson({
        'id': 'th1',
        'title': 'Hội thoại mới',
      });
      expect(c.id, 'th1');
      expect(c.title, 'Hội thoại mới');
    });

    test('MockAssistantRepository trả thread mặc định', () async {
      final c = await MockAssistantRepository().getCurrentConversation();
      expect(c.id, isNotEmpty);
    });

    test('MockMarketplaceChatRepository unread-count = 0 (như backend)', () async {
      expect(await MockMarketplaceChatRepository().getUnreadCount(), 0);
    });

    test('UploadedFile parse {url, fileId}', () {
      final f = UploadedFile.fromJson({
        'url': '/uploads/x.jpg',
        'fileId': 'f1',
      });
      expect(f.url, '/uploads/x.jpg');
      expect(f.fileId, 'f1');
    });

    test('MockFileUploadRepository upload nhiều file', () async {
      final files = await MockFileUploadRepository().uploadMultiple([
        XFile('/tmp/1.jpg', name: '1.jpg'),
        XFile('/tmp/2.jpg', name: '2.jpg'),
      ]);
      expect(files.length, 2);
    });
  });
}
