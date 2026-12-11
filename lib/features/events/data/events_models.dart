/// Model sự kiện + gặp gỡ (meetup).
/// Backend: `GET/POST /v1/api/events`, `GET /events/mine`,
/// `GET /events/{id}` ({event, attendees}),
/// `POST /events/{id}/attend` {status: going|interested};
/// `GET/POST /v1/api/meetups`, `GET /meetups/mine`,
/// `GET /meetups/context?lat&lon`
/// Parse chịu được field thiếu/null.
class EventItem {
  const EventItem({
    required this.id,
    required this.creatorId,
    required this.title,
    this.description = '',
    this.city = '',
    this.placeId,
    required this.startTime,
    required this.endTime,
    this.createdAt,
    this.attendeeCount,
    this.category = 'Sự kiện',
    this.ticketPriceVnd = 0,
    this.image = '',
  });

  final String id;
  final String creatorId;
  final String title;
  final String description;
  final String city;
  final String? placeId;
  final DateTime startTime;
  final DateTime endTime;
  final DateTime? createdAt;

  /// Loại sự kiện (Tham quan/Âm nhạc/Thể thao/Ẩm thực/Trải nghiệm...).
  /// Backend hiện chưa trả field này nên mặc định 'Sự kiện'.
  final String category;

  /// Giá vé 1 người (VND). 0 = miễn phí / chưa có dữ liệu giá.
  final int ticketPriceVnd;

  /// Ảnh bìa (asset path hoặc URL). Rỗng = không hiện ảnh.
  final String image;

  /// Số người tham gia (chỉ có khi server trả — `EventOut` của backend
  /// hiện KHÔNG có field này nên list chỉ hiện khi có dữ liệu; số liệu
  /// đầy đủ luôn có ở màn chi tiết qua danh sách attendees).
  final int? attendeeCount;

  factory EventItem.fromJson(Map<String, dynamic> json) {
    DateTime parseTime(dynamic v, DateTime fallback) {
      if (v is String) return DateTime.tryParse(v) ?? fallback;
      return fallback;
    }

    // Ảnh: `image` (chuỗi) hoặc phần tử đầu của `images`
    // (chuỗi, hoặc map có `url`/`path`).
    String parseImage() {
      final single = json['image'];
      if (single is String && single.isNotEmpty) return single;
      final list = json['images'];
      if (list is List && list.isNotEmpty) {
        final first = list.first;
        if (first is String) return first;
        if (first is Map) {
          final url = first['url'] ?? first['path'];
          if (url is String) return url;
        }
      }
      return '';
    }

    final rawCategory = json['category'];
    final now = DateTime.now();
    return EventItem(
      id: json['id'] as String? ?? '',
      creatorId: json['creatorId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      city: json['city'] as String? ?? '',
      placeId: json['placeId'] as String?,
      startTime: parseTime(json['startTime'], now),
      endTime: parseTime(json['endTime'], now.add(const Duration(hours: 2))),
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      attendeeCount:
          (json['attendeeCount'] as num?)?.toInt() ??
          (json['attendeesCount'] as num?)?.toInt() ??
          (json['goingCount'] as num?)?.toInt() ??
          (json['attendee_count'] as num?)?.toInt(),
      category: rawCategory is String && rawCategory.isNotEmpty
          ? rawCategory
          : 'Sự kiện',
      ticketPriceVnd:
          (json['ticketPriceVnd'] as num?)?.toInt() ??
          (json['priceVnd'] as num?)?.toInt() ??
          (json['price_minor'] as num?)?.toInt() ??
          0,
      image: parseImage(),
    );
  }
}

class EventAttendee {
  const EventAttendee({
    required this.id,
    required this.eventId,
    required this.userId,
    this.status = 'going',
    this.createdAt,
  });

  final String id;
  final String eventId;
  final String userId;

  /// going | interested
  final String status;
  final DateTime? createdAt;

  factory EventAttendee.fromJson(Map<String, dynamic> json) => EventAttendee(
    id: json['id'] as String? ?? '',
    eventId: json['eventId'] as String? ?? '',
    userId: json['userId'] as String? ?? '',
    status: json['status'] as String? ?? 'going',
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}

class MeetupItem {
  const MeetupItem({
    required this.id,
    required this.creatorId,
    required this.title,
    this.description = '',
    this.city = '',
    required this.lat,
    required this.lng,
    required this.time,
    this.createdAt,
    this.distanceKm,
  });

  final String id;
  final String creatorId;
  final String title;
  final String description;

  /// Thành phố của buổi gặp gỡ (lọc theo chip thành phố).
  /// Backend hiện chưa trả field này nên mặc định rỗng.
  final String city;
  final double lat;
  final double lng;
  final DateTime time;
  final DateTime? createdAt;

  /// Chỉ có khi lấy qua /meetups/context.
  final double? distanceKm;

  factory MeetupItem.fromJson(Map<String, dynamic> json) => MeetupItem(
    id: json['id'] as String? ?? '',
    creatorId: json['creatorId'] as String? ?? '',
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    city: json['city'] as String? ?? '',
    lat: (json['lat'] as num?)?.toDouble() ?? 0,
    lng: (json['lng'] as num?)?.toDouble() ?? 0,
    time: json['time'] is String
        ? DateTime.tryParse(json['time'] as String) ?? DateTime.now()
        : DateTime.now(),
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
    distanceKm: (json['distanceKm'] as num?)?.toDouble(),
  );
}
