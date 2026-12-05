/// Model thông báo / lời mời / yêu cầu — khớp schema backend-full
/// (schemas_system.py: NotificationOut, schemas_trips_places.py:
/// TripInvitationOut, TripAccessRequestOut). Mọi shape backend đều là
/// SUY LUẬN, chưa đối chiếu traffic thật nên fromJson chịu được field
/// thiếu/null.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body = '',
    this.refType,
    this.refId,
    this.isRead = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] as Object?)?.toString() ?? '',
      type: (json['type'] as String?) ?? 'all',
      title: (json['title'] as String?) ?? 'Thông báo',
      body: (json['body'] as String?) ?? '',
      refType: json['refType'] as String?,
      refId: (json['refId'] as Object?)?.toString(),
      isRead: json['isRead'] as bool? ?? false,
      createdAt: json['createdAt'] as String?,
    );
  }

  final String id;
  final String type;
  final String title;
  final String body;
  final String? refType;
  final String? refId;
  final bool isRead;
  final String? createdAt;

  /// Nhãn ngày ngắn gọn, ví dụ "2026-12-05". Không parse DateTime để
  /// tránh crash khi backend trả format khác.
  String get dateLabel {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    return raw.split('T').first;
  }

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    refType: refType,
    refId: refId,
    isRead: isRead ?? this.isRead,
    createdAt: createdAt,
  );
}

class TripInvitation {
  const TripInvitation({
    required this.id,
    required this.tripId,
    this.inviterId = '',
    this.status = 'pending',
    this.tripTitle,
    this.createdAt,
  });

  factory TripInvitation.fromJson(Map<String, dynamic> json) {
    return TripInvitation(
      id: (json['id'] as Object?)?.toString() ?? '',
      tripId: (json['tripId'] as Object?)?.toString() ?? '',
      inviterId: (json['inviterId'] as Object?)?.toString() ?? '',
      status: (json['status'] as String?) ?? 'pending',
      tripTitle: json['tripTitle'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }

  final String id;
  final String tripId;
  final String inviterId;
  final String status;
  final String? tripTitle;
  final String? createdAt;

  String get displayTitle =>
      (tripTitle != null && tripTitle!.isNotEmpty) ? tripTitle! : 'Chuyến đi';
}

class TripAccessRequest {
  const TripAccessRequest({
    required this.id,
    required this.tripId,
    this.requesterId = '',
    this.status = 'pending',
    this.message,
    this.tripTitle,
    this.createdAt,
  });

  factory TripAccessRequest.fromJson(Map<String, dynamic> json) {
    return TripAccessRequest(
      id: (json['id'] as Object?)?.toString() ?? '',
      tripId: (json['tripId'] as Object?)?.toString() ?? '',
      requesterId: (json['requesterId'] as Object?)?.toString() ?? '',
      status: (json['status'] as String?) ?? 'pending',
      message: json['message'] as String?,
      tripTitle: json['tripTitle'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }

  final String id;
  final String tripId;
  final String requesterId;
  final String status;
  final String? message;
  final String? tripTitle;
  final String? createdAt;

  String get displayTitle =>
      (tripTitle != null && tripTitle!.isNotEmpty) ? tripTitle! : 'Chuyến đi';
}
