import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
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

  /// §7.2: thiết bị đã đăng ký push của tôi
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

class MockNotificationsRepository implements NotificationsRepository {
  final List<AppNotification> _items = [
    const AppNotification(
      id: 'n_mock_1',
      type: 'invite',
      title: 'Kim mời bạn vào chuyến "Huế 3N2D"',
      body: 'Chuyến đi Huế 3 ngày 2 đêm, 12 người — chạm để xem lời mời.',
      isRead: false,
      createdAt: '2026-12-05',
    ),
    const AppNotification(
      id: 'n_mock_2',
      type: 'request',
      title: 'Linh xin vào chuyến "Hà Nội cuối tuần"',
      body: 'Linh muốn tham gia chuyến đi của bạn.',
      isRead: false,
      createdAt: '2026-12-04',
    ),
    const AppNotification(
      id: 'n_mock_3',
      type: 'all',
      title: 'Pengoo: Huế đang đẹp nhất năm',
      body: 'Trời se lạnh, hoa nở rộ — lên đường thôi!',
      isRead: true,
      createdAt: '2026-12-03',
    ),
  ];

  final List<TripInvitation> _invitations = const [
    TripInvitation(
      id: 'inv_mock_1',
      tripId: 'trip_hue',
      inviterId: 'Kim',
      tripTitle: 'Huế 3N2D',
    ),
  ];

  final List<TripAccessRequest> _requests = const [
    TripAccessRequest(
      id: 'req_mock_1',
      tripId: 'trip_hn',
      requesterId: 'Linh',
      tripTitle: 'Hà Nội cuối tuần',
      message: 'Cho mình tham gia với nhé!',
    ),
  ];

  @override
  Future<List<AppNotification>> getNotifications({String type = 'all'}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (type == 'all') return List.of(_items);
    return _items.where((n) => n.type == type).toList();
  }

  @override
  Future<int> getUnreadCount() async =>
      _items.where((n) => !n.isRead).length;

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markRead(String id) async {
    final i = _items.indexWhere((n) => n.id == id);
    if (i != -1) _items[i] = _items[i].copyWith(isRead: true);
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

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
      if (EnvConfig.useMock) return MockNotificationsRepository();
      return RemoteNotificationsRepository(ref.watch(dioClientProvider));
    });
