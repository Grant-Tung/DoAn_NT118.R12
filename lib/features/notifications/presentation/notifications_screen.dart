import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../application/notifications_provider.dart';
import '../data/notification_models.dart';

/// Màn hình Thông báo: thẻ nhắc "Đừng bỏ lỡ cuộc vui nào! 🎉" +
/// nút "Bật ngay" màu hồng, 3 tab Tất cả / Lời mời / Yêu cầu, empty state Grunt.
/// nối backend thật — GET /notifications, /unread-count, /read-all,
/// /{id}/read; tab Lời mời/Yêu cầu lấy từ /trips/invitations/pending và
/// /trips/access-requests/pending. Chưa có FCM push thật nên nút "Bật ngay"
/// chỉ bật thông báo trong app, không giả vờ đăng ký push.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const _tabs = ['Tất cả', 'Lời mời', 'Yêu cầu'];
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Thông báo',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
        actions: [
          if (state.unreadCount > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllRead(),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Đánh dấu tất cả đã đọc',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
      body: SkyBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildPromoCard(context),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < _tabs.length; i++) ...[
                        if (i > 0) const SizedBox(width: 20),
                        InkWell(
                          onTap: () => setState(() => _selectedTab = i),
                          child: Container(
                            padding: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: i == _selectedTab
                                      ? AppColors.textPrimary(context)
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _tabs[i],
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: i == _selectedTab
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: i == _selectedTab
                                        ? AppColors.textPrimary(context)
                                        : AppColors.textSecondary(context),
                                  ),
                                ),
                                if (i == 0 && state.unreadCount > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: AppColors.accentPink,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${state.unreadCount}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                                if (i == 1 && state.invitations.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  _countBadge(state.invitations.length),
                                ],
                                if (i == 2 && state.requests.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  _countBadge(state.requests.length),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildTabBody(context, state)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _countBadge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildTabBody(BuildContext context, NotificationsState state) {
    if (state.isLoading &&
        state.notifications.isEmpty &&
        state.invitations.isEmpty &&
        state.requests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null &&
        state.notifications.isEmpty &&
        state.invitations.isEmpty &&
        state.requests.isEmpty) {
      return _buildError(context, state.error!);
    }
    if (_selectedTab == 1) return _buildInvitations(context, state);
    if (_selectedTab == 2) return _buildRequests(context, state);
    return _buildNotificationList(context, state);
  }

  Widget _buildError(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary(context)),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => ref.read(notificationsProvider.notifier).load(),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({String? actionLabel, VoidCallback? onAction}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 48, bottom: 48),
      child: Column(
        children: [
          const Center(child: GruntMascot(size: 120)),
          const SizedBox(height: 16),
          Text(
            'Chưa có thông báo nào cả',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNotificationList(
    BuildContext context,
    NotificationsState state,
  ) {
    if (state.notifications.isEmpty) {
      return _buildEmptyState();
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(notificationsProvider.notifier).load(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
        itemCount: state.notifications.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final n = state.notifications[i];
          return _NotificationTile(
            notification: n,
            onTap: () {
              // Đánh dấu đã đọc (lưu local) rồi mở đúng màn đích:
              // chuyến / bài viết / hồ sơ / đơn đặt...
              if (!n.isRead) {
                ref.read(notificationsProvider.notifier).markRead(n.id);
              }
              final route = n.targetRoute;
              if (route != null) context.push(route);
            },
          );
        },
      ),
    );
  }

  Widget _buildInvitations(BuildContext context, NotificationsState state) {
    if (state.invitations.isEmpty) {
      return _buildEmptyState(
        actionLabel: 'Nhập mã tham gia chuyến đi',
        onAction: () => context.push('/trips/join'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
      itemCount: state.invitations.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final inv = state.invitations[i];
        return _InviteCard(
          title: inv.displayTitle,
          subtitle: 'Bạn được mời tham gia chuyến đi này',
          onTap: () => context.push('/trips/${inv.tripId}'),
          onAccept: () async {
            final ok = await ref
                .read(notificationsProvider.notifier)
                .respondInvitation(inv.id, true);
            if (context.mounted) {
              showTopAppToast(
                context,
                ok ? 'Đã tham gia ${inv.displayTitle}' : 'Chấp nhận thất bại',
              );
            }
          },
          onDecline: () async {
            final ok = await ref
                .read(notificationsProvider.notifier)
                .respondInvitation(inv.id, false);
            if (context.mounted) {
              showTopAppToast(
                context,
                ok ? 'Đã từ chối lời mời' : 'Từ chối thất bại',
              );
            }
          },
        );
      },
    );
  }

  Widget _buildRequests(BuildContext context, NotificationsState state) {
    if (state.requests.isEmpty) return _buildEmptyState();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
      itemCount: state.requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final req = state.requests[i];
        return _InviteCard(
          onTap: () => context.push('/shared-trip/${req.tripId}'),
          title: req.displayTitle,
          subtitle: (req.message != null && req.message!.isNotEmpty)
              ? req.message!
              : 'Có người xin vào chuyến đi của bạn',
          onAccept: () async {
            final ok = await ref
                .read(notificationsProvider.notifier)
                .respondAccessRequest(req.id, true);
            if (context.mounted) {
              showTopAppToast(
                context,
                ok ? 'Đã duyệt yêu cầu' : 'Duyệt thất bại',
              );
            }
          },
          onDecline: () async {
            final ok = await ref
                .read(notificationsProvider.notifier)
                .respondAccessRequest(req.id, false);
            if (context.mounted) {
              showTopAppToast(
                context,
                ok ? 'Đã từ chối yêu cầu' : 'Từ chối thất bại',
              );
            }
          },
        );
      },
    );
  }

  Widget _buildPromoCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.screenBg(context),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.notifications_outlined,
                      size: 27,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đừng bỏ lỡ cuộc vui nào! 🎉',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bật thông báo để biết ngay khi bạn bè thả tim, nhắn tin hay rủ bạn lên đường.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _miniItem(context, Icons.favorite_border, 'Lượt thích'),
                        _miniItem(
                          context,
                          Icons.chat_bubble_outline,
                          'Tin nhắn',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _miniItem(
                      context,
                      Icons.notifications_active_outlined,
                      'Nhắc lịch',
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                // /devices: chưa có FCM push thật nên chỉ bật thông
                // báo trong app — KHÔNG giả vờ đăng ký push. Trạng thái
                // đăng ký thiết bị xem ở `deviceRegistrationProvider`
                // (hiện là "Thông báo đẩy chưa thiết lập").
                onPressed: () => showTopAppToast(
                  context,
                  'Thông báo đẩy chưa thiết lập — đã bật thông báo trong app',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: const Text(
                  'Bật ngay',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniItem(BuildContext context, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary(context)),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  IconData get _typeIcon => switch (notification.type) {
    'invite' => Icons.mail_outline,
    'request' => Icons.group_add_outlined,
    'comment' => Icons.chat_bubble_outline,
    'like' => Icons.favorite_border,
    'follow' => Icons.person_add_alt_outlined,
    'reminder' => Icons.alarm_outlined,
    'booking' => Icons.confirmation_number_outlined,
    'suggestion' => Icons.explore_outlined,
    _ => Icons.notifications_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final avatar = n.avatarUrl;
    final timeLabel = n.relativeTimeLabel();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppColors.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          // Chưa đọc nổi bật: nền hồng nhạt + viền nhấn; đã đọc nền thẻ thường.
          color: n.isRead
              ? AppColors.cardBg(context)
              : AppColors.accentPink.withValues(
                  alpha: AppColors.isDark(context) ? 0.16 : 0.08,
                ),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          border: n.isRead
              ? null
              : Border.all(color: AppColors.accentPink.withValues(alpha: 0.35)),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (avatar != null && avatar.isNotEmpty)
                  ClipOval(child: AppImage(path: avatar, width: 48, height: 48))
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_typeIcon, color: AppColors.primary),
                  ),
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.cardBg(context),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(_typeIcon, size: 11, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  if (n.body.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      n.body,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                  if (timeLabel.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: n.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                        color: n.isRead
                            ? AppColors.textSecondary(context)
                            : AppColors.accentPink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!n.isRead)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(top: 6, left: 8),
                decoration: const BoxDecoration(
                  color: AppColors.accentPink,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.title,
    required this.subtitle,
    required this.onAccept,
    required this.onDecline,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  /// Chạm vào thẻ (ngoài 2 nút) mở chi tiết chuyến đi liên quan.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppColors.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onAccept,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    child: const Text('Chấp nhận'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    child: const Text('Từ chối'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
