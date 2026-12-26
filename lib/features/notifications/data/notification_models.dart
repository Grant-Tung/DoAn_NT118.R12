/// Model thông báo / lời mời / yêu cầu — khớp schema backend
/// (schemas_system.py: NotificationOut, schemas_trips_places.py:
/// TripInvitationOut, TripAccessRequestOut). Mọi shape backend đều là
/// fromJson chịu được field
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
    this.avatarUrl,
    this.route,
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
      avatarUrl: json['avatarUrl'] as String? ?? json['imageUrl'] as String?,
      route: json['route'] as String?,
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

  /// Avatar người gửi / ảnh minh họa (asset local hoặc URL).
  final String? avatarUrl;

  /// Route mở khi chạm thông báo (chuyến/bài/hồ sơ/gợi ý...).
  /// Null thì màn tự suy từ [refType]/[refId].
  final String? route;

  /// Đích điều hướng hiệu lực của thông báo.
  String? get targetRoute {
    if (route != null && route!.isNotEmpty) return route;
    final id = refId;
    if (id == null || id.isEmpty) return null;
    return switch (refType) {
      'trip' => '/trips/$id',
      'sharedTrip' => '/shared-trip/$id',
      'post' => '/home/post/$id',
      'user' => '/users/$id',
      'place' => '/place/$id',
      'food' => '/food/$id',
      'suggestion' => '/suggestions',
      _ => null,
    };
  }

  /// Nhãn ngày ngắn gọn. Không parse DateTime để
  /// tránh crash khi backend trả format khác.
  String get dateLabel {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    return raw.split('T').first;
  }

  /// Thời gian tương đối: "Vừa xong", "25 phút trước", "2 giờ trước",
  /// "Hôm qua", "3 ngày trước"... Format lạ thì rơi về [dateLabel].
  String relativeTimeLabel([DateTime? now]) {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return dateLabel;
    final diff = (now ?? DateTime.now()).difference(parsed);
    if (diff.isNegative || diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays == 1) return 'Hôm qua';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    if (diff.inDays < 30) return '${diff.inDays ~/ 7} tuần trước';
    return '${parsed.day}/${parsed.month}/${parsed.year}';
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
    avatarUrl: avatarUrl,
    route: route,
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
