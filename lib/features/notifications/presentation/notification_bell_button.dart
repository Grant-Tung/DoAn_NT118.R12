import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../application/notifications_provider.dart';

/// Nút chuông thông báo kèm badge số chưa đọc (Task 10).
///
/// Badge đọc thẳng từ [notificationsProvider] nên sau khi mở màn
/// Thông báo và đọc một mục, quay lại badge giảm ngay; trạng thái đã
/// đọc lưu local nên mở lại app badge vẫn đúng.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key, this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      notificationsProvider.select((s) => s.unreadCount),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleIconButton(
          icon: Icons.notifications_outlined,
          size: size,
          onTap: () => context.push('/notifications'),
        ),
        if (unread > 0)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              key: const ValueKey('notification-unread-badge'),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: AppColors.accentPink,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.cardBg(context),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
