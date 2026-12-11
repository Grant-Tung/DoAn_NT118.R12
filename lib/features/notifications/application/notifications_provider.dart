import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_models.dart';
import '../data/notification_models.dart';
import '../data/notifications_repository.dart';

class NotificationsState {
  const NotificationsState({
    this.notifications = const [],
    this.invitations = const [],
    this.requests = const [],
    this.unreadCount = 0,
    this.registeredDevices = const [],
    this.isLoading = false,
    this.error,
  });

  final List<AppNotification> notifications;
  final List<TripInvitation> invitations;
  final List<TripAccessRequest> requests;
  final int unreadCount;

  /// thiết bị đã đăng ký push (`GET /notifications/devices`).
  final List<DeviceInfo> registeredDevices;
  final bool isLoading;
  final String? error;

  NotificationsState copyWith({
    List<AppNotification>? notifications,
    List<TripInvitation>? invitations,
    List<TripAccessRequest>? requests,
    int? unreadCount,
    List<DeviceInfo>? registeredDevices,
    bool? isLoading,
    String? error,
  }) => NotificationsState(
    notifications: notifications ?? this.notifications,
    invitations: invitations ?? this.invitations,
    requests: requests ?? this.requests,
    unreadCount: unreadCount ?? this.unreadCount,
    registeredDevices: registeredDevices ?? this.registeredDevices,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class NotificationsNotifier extends Notifier<NotificationsState> {
  @override
  NotificationsState build() {
    Future.microtask(load);
    return const NotificationsState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(notificationsRepositoryProvider);
    List<AppNotification> notifications = state.notifications;
    List<TripInvitation> invitations = state.invitations;
    List<TripAccessRequest> requests = state.requests;
    int unreadCount = state.unreadCount;
    List<DeviceInfo> registeredDevices = state.registeredDevices;
    String? error;
    // Mỗi nguồn tải riêng — một nguồn lỗi không làm mất các nguồn còn lại.
    try {
      notifications = await repo.getNotifications();
    } catch (e) {
      error = 'Không tải được thông báo: $e';
    }
    try {
      unreadCount = await repo.getUnreadCount();
    } catch (_) {}
    try {
      invitations = await repo.getPendingInvitations();
    } catch (_) {}
    try {
      requests = await repo.getPendingAccessRequests();
    } catch (_) {}
    try {
      registeredDevices = await repo.getRegisteredDevices();
    } catch (_) {}
    state = state.copyWith(
      notifications: notifications,
      invitations: invitations,
      requests: requests,
      unreadCount: unreadCount,
      registeredDevices: registeredDevices,
      isLoading: false,
      error: error,
    );
  }

  Future<void> markRead(String id) async {
    // Chỉ trừ badge khi mục đó đang chưa đọc — chạm lại thông báo đã
    // đọc không làm số chưa đọc tụt sai. Trạng thái đã đọc được
    // repository lưu local (tp_v1_notifications_read ở bản mock).
    final wasUnread = state.notifications.any((n) => n.id == id && !n.isRead);
    state = state.copyWith(
      notifications: [
        for (final n in state.notifications)
          n.id == id ? n.copyWith(isRead: true) : n,
      ],
      unreadCount: wasUnread && state.unreadCount > 0
          ? state.unreadCount - 1
          : state.unreadCount,
    );
    try {
      await ref.read(notificationsRepositoryProvider).markRead(id);
    } catch (_) {
      // Đã cập nhật UI lạc quan; lỗi mạng không hoàn tác.
    }
  }

  Future<void> markAllRead() async {
    state = state.copyWith(
      notifications: [
        for (final n in state.notifications) n.copyWith(isRead: true),
      ],
      unreadCount: 0,
    );
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
    } catch (_) {}
  }

  Future<bool> respondInvitation(String id, bool accept) async {
    try {
      await ref
          .read(notificationsRepositoryProvider)
          .respondInvitation(id, accept);
      state = state.copyWith(
        invitations: state.invitations.where((i) => i.id != id).toList(),
      );
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Xử lý lời mời thất bại: $e');
      return false;
    }
  }

  Future<bool> respondAccessRequest(String id, bool approve) async {
    try {
      await ref
          .read(notificationsRepositoryProvider)
          .respondAccessRequest(id, approve);
      state = state.copyWith(
        requests: state.requests.where((r) => r.id != id).toList(),
      );
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Xử lý yêu cầu thất bại: $e');
      return false;
    }
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsState>(
      NotificationsNotifier.new,
    );
