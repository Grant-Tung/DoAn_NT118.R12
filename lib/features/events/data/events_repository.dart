import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../explore/data/mock_catalog.dart';
import 'events_models.dart';

abstract interface class EventsRepository {
  Future<List<EventItem>> listEvents({String? city});
  Future<List<EventItem>> myEvents();

  /// Trả về (sự kiện, danh sách người tham gia).
  Future<({EventItem event, List<EventAttendee> attendees})> getEvent(
    String eventId,
  );

  Future<EventItem> createEvent({
    required String title,
    required String description,
    required String city,
    String? placeId,
    required DateTime startTime,
    required DateTime endTime,
  });

  /// Tham gia / bày tỏ quan tâm. status: 'going' | 'interested'.
  /// LƯU Ý: backend KHÔNG có endpoint hủy tham gia — chỉ đổi trạng thái.
  Future<EventAttendee> attendEvent(String eventId, String status);

  Future<List<MeetupItem>> listMeetups();
  Future<List<MeetupItem>> myMeetups();
  Future<MeetupItem> createMeetup({
    required String title,
    required String description,
    required double lat,
    required double lng,
    required DateTime time,
  });

  /// Meetup gần vị trí + giờ gợi ý.
  Future<({List<MeetupItem> nearby, DateTime? suggestedTime})> meetupContext(
    double lat,
    double lng,
  );
}

List<EventItem> _parseEvents(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(EventItem.fromJson)
      .toList();
}

List<MeetupItem> _parseMeetups(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(MeetupItem.fromJson)
      .toList();
}

class MockEventsRepository implements EventsRepository {
  /// Seed từ [MockCatalog.events] (bản copy mutable để [createEvent]
  /// chèn sự kiện mới lên đầu mà không sửa catalog dùng chung).
  final List<EventItem> _events = List.of(MockCatalog.events);

  /// Seed gặp gỡ đủ 3 thành phố chính (Hà Nội/Huế/Đà Lạt), thời gian
  /// luôn ở tương lai so với lúc khởi tạo repository.
  final List<MeetupItem> _meetups = [
    MeetupItem(
      id: 'mu_mock_1',
      creatorId: 'u_mock',
      title: 'Cà phê sáng phố cổ',
      description: 'Ngồi cà phê trứng, bàn lịch trình cuối tuần.',
      city: 'Hà Nội',
      lat: 21.0285,
      lng: 105.8542,
      time: DateTime.now().add(const Duration(days: 1, hours: 8)),
      distanceKm: 1.2,
    ),
    MeetupItem(
      id: 'mu_hue_1',
      creatorId: 'u_mock',
      title: 'Cà phê bờ sông Hương chiều cuối tuần',
      description:
          'Hẹn nhau ở phố đi bộ Nguyễn Đình Chiểu, '
          'đi dạo cầu Trường Tiền rồi ăn chè.',
      city: 'Huế',
      lat: 16.4637,
      lng: 107.5909,
      time: DateTime.now().add(const Duration(days: 3, hours: 16)),
      distanceKm: 0.8,
    ),
    MeetupItem(
      id: 'mu_dl_1',
      creatorId: 'u_mock',
      title: 'Dạo chợ đêm Đà Lạt cùng nhóm mới',
      description:
          'Gặp ở quảng trường Lâm Viên, ăn bánh tráng nướng '
          'và sữa đậu nành nóng.',
      city: 'Đà Lạt',
      lat: 11.9425,
      lng: 108.4383,
      time: DateTime.now().add(const Duration(days: 4, hours: 19)),
      distanceKm: 1.5,
    ),
    MeetupItem(
      id: 'mu_hn_2',
      creatorId: 'u_mock',
      title: 'Đi bộ quanh Hồ Tây ngắm hoàng hôn',
      description:
          'Xuất phát từ chùa Trấn Quốc, đi bộ ven hồ '
          'rồi ăn kem Hồ Tây.',
      city: 'Hà Nội',
      lat: 21.0479,
      lng: 105.8367,
      time: DateTime.now().add(const Duration(days: 6, hours: 17)),
      distanceKm: 3.4,
    ),
  ];

  @override
  Future<List<EventItem>> listEvents({String? city}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (city == null || city.isEmpty || city == 'Tất cả') {
      return List.of(_events);
    }
    return _events.where((e) => e.city == city).toList();
  }

  @override
  Future<List<EventItem>> myEvents() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // Demo: tài khoản mẫu đã tham gia 2 sự kiện gốc (ev_mock_1/2) và mọi
    // sự kiện tự tạo; các sự kiện còn lại trong catalog chưa tham gia.
    return _events
        .where(
          (e) =>
              e.creatorId == 'me' || e.id == 'ev_mock_1' || e.id == 'ev_mock_2',
        )
        .toList();
  }

  @override
  Future<({EventItem event, List<EventAttendee> attendees})> getEvent(
    String eventId,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final event = _events.firstWhere(
      (e) => e.id == eventId,
      orElse: () => _events.first,
    );
    return (event: event, attendees: const <EventAttendee>[]);
  }

  @override
  Future<EventItem> createEvent({
    required String title,
    required String description,
    required String city,
    String? placeId,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = EventItem(
      id: 'ev_mock_${DateTime.now().millisecondsSinceEpoch}',
      creatorId: 'me',
      title: title,
      description: description,
      city: city,
      placeId: placeId,
      startTime: startTime,
      endTime: endTime,
    );
    _events.insert(0, item);
    return item;
  }

  @override
  Future<EventAttendee> attendEvent(String eventId, String status) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return EventAttendee(
      id: 'att_mock_${DateTime.now().millisecondsSinceEpoch}',
      eventId: eventId,
      userId: 'me',
      status: status,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<List<MeetupItem>> listMeetups() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_meetups);
  }

  @override
  Future<List<MeetupItem>> myMeetups() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_meetups);
  }

  @override
  Future<MeetupItem> createMeetup({
    required String title,
    required String description,
    required double lat,
    required double lng,
    required DateTime time,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = MeetupItem(
      id: 'mu_mock_${DateTime.now().millisecondsSinceEpoch}',
      creatorId: 'me',
      title: title,
      description: description,
      lat: lat,
      lng: lng,
      time: time,
    );
    _meetups.insert(0, item);
    return item;
  }

  @override
  Future<({List<MeetupItem> nearby, DateTime? suggestedTime})> meetupContext(
    double lat,
    double lng,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return (
      nearby: List.of(_meetups),
      suggestedTime: DateTime.now().add(const Duration(hours: 1)),
    );
  }
}

class RemoteEventsRepository implements EventsRepository {
  RemoteEventsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<EventItem>> listEvents({String? city}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.events,
      queryParameters: {
        if (city != null && city.isNotEmpty && city != 'Tất cả') 'city': city,
        'limit': 50,
      },
    );
    return _parseEvents(res.data);
  }

  @override
  Future<List<EventItem>> myEvents() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.eventsMine,
      queryParameters: const {'limit': 50},
    );
    return _parseEvents(res.data);
  }

  @override
  Future<({EventItem event, List<EventAttendee> attendees})> getEvent(
    String eventId,
  ) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.events}/$eventId',
    );
    final data = res.data ?? const {};
    final eventJson = data['event'];
    final rawAtt = data['attendees'];
    return (
      event: EventItem.fromJson(
        eventJson is Map<String, dynamic> ? eventJson : const {},
      ),
      attendees: rawAtt is List
          ? rawAtt
                .whereType<Map<String, dynamic>>()
                .map(EventAttendee.fromJson)
                .toList()
          : const <EventAttendee>[],
    );
  }

  @override
  Future<EventItem> createEvent({
    required String title,
    required String description,
    required String city,
    String? placeId,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.events,
      data: {
        'title': title,
        'description': description,
        'city': city,
        if (placeId != null) 'placeId': placeId,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
      },
    );
    return EventItem.fromJson(res.data ?? const {});
  }

  @override
  Future<EventAttendee> attendEvent(String eventId, String status) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.events}/$eventId/attend',
      data: {'status': status},
    );
    return EventAttendee.fromJson(res.data ?? const {});
  }

  @override
  Future<List<MeetupItem>> listMeetups() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.meetups,
      queryParameters: const {'limit': 50},
    );
    return _parseMeetups(res.data);
  }

  @override
  Future<List<MeetupItem>> myMeetups() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.meetupsMine,
      queryParameters: const {'limit': 50},
    );
    return _parseMeetups(res.data);
  }

  @override
  Future<MeetupItem> createMeetup({
    required String title,
    required String description,
    required double lat,
    required double lng,
    required DateTime time,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.meetups,
      data: {
        'title': title,
        'description': description,
        'lat': lat,
        'lng': lng,
        'time': time.toIso8601String(),
      },
    );
    return MeetupItem.fromJson(res.data ?? const {});
  }

  @override
  Future<({List<MeetupItem> nearby, DateTime? suggestedTime})> meetupContext(
    double lat,
    double lng,
  ) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.meetupsContext,
      queryParameters: {'lat': lat, 'lon': lng},
    );
    final data = res.data ?? const {};
    final suggested = data['suggestedTime'];
    return (
      nearby: _parseMeetups(data['nearby']),
      suggestedTime: suggested is String ? DateTime.tryParse(suggested) : null,
    );
  }
}

final eventsRepositoryProvider = Provider<EventsRepository>((ref) {
  if (EnvConfig.useMock) return MockEventsRepository();
  return RemoteEventsRepository(ref.watch(dioClientProvider));
});
