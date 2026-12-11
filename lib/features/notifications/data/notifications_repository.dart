import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_images.dart';
import 'device_models.dart';
import 'notification_models.dart';

abstract interface class NotificationsRepository {
  Future<List<AppNotification>> getNotifications({String type = 'all'});
  Future<int> getUnreadCount();
  Future<void> markAllRead();
  Future<void> markRead(String id);
  Future<List<TripInvitation>> getPendingInvitations();
  Future<void> respondInvitation(String id, bool accept);
  Future<List<TripAccessRequest>> getPendingAccessRequests();
  Future<void> respondAccessRequest(String id, bool approve);

  /// thiết bị đã đăng ký push của tôi
  /// (`GET /v1/api/notifications/devices`).
  Future<List<DeviceInfo>> getRegisteredDevices();
}

List<AppNotification> _parseNotifications(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(AppNotification.fromJson)
      .toList();
}

/// Thông báo demo offline (Task 10): 8 thông báo mẫu sinh động
/// (lời mời chuyến, tương tác bài viết, nhắc lịch trình, đặt chỗ,
/// theo dõi mới...), mỗi mục có avatar/ảnh, thời gian tương đối theo
/// lúc mở app và route đích thật. Trạng thái đã đọc lưu local ở
/// `tp_v1_notifications_read` nên mở lại app vẫn còn nguyên.
class MockNotificationsRepository implements NotificationsRepository {
  MockNotificationsRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  /// Danh sách mẫu, thời gian tính ngược từ hiện tại để nhãn
  /// "25 phút trước / Hôm qua..." luôn hợp lý khi quay demo.
  List<AppNotification> _seed() {
    final now = DateTime.now();
    String ago(Duration d) => now.subtract(d).toIso8601String();
    return [
      AppNotification(
        id: 'n_mock_1',
        type: 'invite',
        title: 'Kim mời bạn vào chuyến "Huế 3N2D"',
        body:
            'Kim Đi Đâu vừa thêm bạn vào chuyến Huế 3 ngày 2 đêm. '
            'Chạm để xem lịch trình và các thành viên.',
        refType: 'trip',
        refId: 'trip_hue_2026',
        route: '/trips/trip_hue_2026',
        avatarUrl: AppImages.woman2,
        isRead: false,
        createdAt: ago(const Duration(minutes: 25)),
      ),
      AppNotification(
        id: 'n_mock_2',
        type: 'comment',
        title: 'Nhu Ngoc Nguyen đã bình luận về chuyến Đà Lạt',
        body:
            '"Cầu Đất sáng nay mây dày lắm, dậy từ 5 giờ là xứng đáng!" '
            'trên bài Đà Lạt 2N1Đ săn mây.',
        refType: 'post',
        refId: 'post_10',
        route: '/home/post/post_10',
        avatarUrl: AppImages.woman3,
        isRead: false,
        createdAt: ago(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'n_mock_3',
        type: 'reminder',
        title: 'Grunt nhắc lịch: Huế 3N2D sắp khởi hành',
        body:
            'Ngày đầu tiên bắt đầu 05:30 ở sân bay Phú Bài. '
            'Kiểm tra lại lịch trình và đồ cần mang nhé!',
        refType: 'trip',
        refId: 'trip_hue_2026',
        route: '/trips/trip_hue_2026',
        avatarUrl: AppImages.gruntMascot,
        isRead: false,
        createdAt: ago(const Duration(hours: 5)),
      ),
      AppNotification(
        id: 'n_mock_4',
        type: 'booking',
        title: 'Đặt chỗ đã được xác nhận',
        body:
            'Meliá Vinpearl Hue — Phòng Deluxe đã giữ phòng cho bạn. '
            'Chạm để xem đơn đặt và mã QR nhận phòng.',
        refType: 'booking',
        route: '/bookings',
        avatarUrl: AppImages.resortPool,
        isRead: false,
        createdAt: ago(const Duration(days: 1)),
      ),
      AppNotification(
        id: 'n_mock_5',
        type: 'follow',
        title: 'Maya bắt đầu theo dõi bạn',
        body:
            '@maya.food sẽ thấy các chuyến đi và bài viết mới của bạn. '
            'Xem hồ sơ foodtour của Maya nào!',
        refType: 'user',
        refId: 'maya',
        route: '/users/maya',
        avatarUrl: AppImages.woman1,
        isRead: false,
        createdAt: ago(const Duration(days: 2)),
      ),
      AppNotification(
        id: 'n_mock_6',
        type: 'like',
        title: 'Linsie đã thả tim bài viết Huế 3N2D',
        body: 'Bài viết đang được nhiều người lưu lại cho chuyến Huế sắp tới.',
        refType: 'post',
        refId: 'post_4',
        route: '/home/post/post_4',
        avatarUrl: AppImages.woman4,
        isRead: true,
        createdAt: ago(const Duration(days: 3)),
      ),
      AppNotification(
        id: 'n_mock_7',
        type: 'request',
        title: 'Linh xin vào chuyến "Hà Nội cuối tuần"',
        body: 'Linsie muốn tham gia chuyến đi của bạn. Chạm để xem hồ sơ.',
        refType: 'user',
        refId: 'linsie',
        route: '/users/linsie',
        avatarUrl: AppImages.woman4,
        isRead: true,
        createdAt: ago(const Duration(days: 4)),
      ),
      AppNotification(
        id: 'n_mock_8',
        type: 'suggestion',
        title: 'Grunt gợi ý: Đà Lạt săn mây cuối tuần này',
        body:
            'Matchaa vừa chia sẻ chuyến Đà Lạt 2N1Đ săn mây, '
            'chi phí chỉ khoảng 2,9 triệu mỗi người.',
        refType: 'sharedTrip',
        refId: 'trip_dalat_2026',
        route: '/shared-trip/trip_dalat_2026',
        avatarUrl: AppImages.mountainClouds,
        isRead: true,
        createdAt: ago(const Duration(days: 6)),
      ),
    ];
  }

  final List<TripInvitation> _invitations = [
    const TripInvitation(
      id: 'inv_mock_1',
      tripId: 'trip_hue_2026',
      inviterId: 'Kim',
      tripTitle: 'Huế 3N2D',
    ),
  ];

  final List<TripAccessRequest> _requests = [
    const TripAccessRequest(
      id: 'req_mock_1',
      tripId: 'trip_hanoi_foodtour_2026',
      requesterId: 'Linh',
      tripTitle: 'Hà Nội cuối tuần',
      message: 'Cho mình tham gia với nhé!',
    ),
  ];

  /// Id thông báo đã đọc lưu local (`tp_v1_notifications_read`,
  /// dạng danh sách {"id": ...} qua LocalDemoStore).
  Future<Set<String>> _readIds() async {
    final items = await _store.readList(LocalDemoStore.notificationsReadKey);
    return {
      for (final item in items)
        if (item['id'] is String) item['id'] as String,
    };
  }

  Future<void> _persistReadIds(Set<String> ids) =>
      _store.writeList(LocalDemoStore.notificationsReadKey, [
        for (final id in ids) {'id': id},
      ]);

  Future<List<AppNotification>> _merged() async {
    final readIds = await _readIds();
    return [
      for (final n in _seed())
        readIds.contains(n.id) ? n.copyWith(isRead: true) : n,
    ];
  }

  @override
  Future<List<AppNotification>> getNotifications({String type = 'all'}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final items = await _merged();
    if (type == 'all') return items;
    return items.where((n) => n.type == type).toList();
  }

  @override
  Future<int> getUnreadCount() async =>
      (await _merged()).where((n) => !n.isRead).length;

  @override
  Future<void> markAllRead() async {
    await _persistReadIds({for (final n in _seed()) n.id});
  }

  @override
  Future<void> markRead(String id) async {
    final ids = await _readIds();
    if (ids.add(id)) await _persistReadIds(ids);
  }

  @override
  Future<List<TripInvitation>> getPendingInvitations() async =>
      List.of(_invitations);

  @override
  Future<void> respondInvitation(String id, bool accept) async {
    _invitations.removeWhere((i) => i.id == id);
  }

  @override
  Future<List<TripAccessRequest>> getPendingAccessRequests() async =>
      List.of(_requests);

  @override
  Future<void> respondAccessRequest(String id, bool approve) async {
    _requests.removeWhere((r) => r.id == id);
  }

  @override
  Future<List<DeviceInfo>> getRegisteredDevices() async => const [];
}

class RemoteNotificationsRepository implements NotificationsRepository {
  RemoteNotificationsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<AppNotification>> getNotifications({String type = 'all'}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.notifications,
      queryParameters: {'type': type, 'limit': 50},
    );
    return _parseNotifications(res.data);
  }

  @override
  Future<int> getUnreadCount() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.notificationsUnreadCount,
    );
    return (res.data?['count'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> markAllRead() async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.notificationsReadAll,
    );
  }

  @override
  Future<void> markRead(String id) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.notifications}/$id/read',
    );
  }

  @override
  Future<List<TripInvitation>> getPendingInvitations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.tripsInvitationsPending,
      queryParameters: const {'limit': 50},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(TripInvitation.fromJson)
        .toList();
  }

  @override
  Future<void> respondInvitation(String id, bool accept) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '/v1/api/trips/invitations/$id/${accept ? 'accept' : 'decline'}',
    );
  }

  @override
  Future<List<TripAccessRequest>> getPendingAccessRequests() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.tripsAccessRequestsPending,
      queryParameters: const {'limit': 50},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(TripAccessRequest.fromJson)
        .toList();
  }

  @override
  Future<void> respondAccessRequest(String id, bool approve) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      '/v1/api/trips/access-requests/$id/${approve ? 'approve' : 'reject'}',
    );
  }

  @override
  Future<List<DeviceInfo>> getRegisteredDevices() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.notificationsDevices,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(DeviceInfo.fromJson)
        .toList();
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  if (EnvConfig.useMock) return MockNotificationsRepository();
  return RemoteNotificationsRepository(ref.watch(dioClientProvider));
});
