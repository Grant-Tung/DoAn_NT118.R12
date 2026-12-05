import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import 'offline_provider.dart';

/// Banner mất mạng + hàng đợi đồng bộ (P1-10), đặt ở đầu mọi màn trong
/// shell chính. Ẩn hoàn toàn khi có mạng và không có thao tác chờ.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(offlineProvider);
    if (offline.isOnline && offline.pendingCount == 0) {
      return const SizedBox.shrink();
    }

    final message = !offline.isOnline
        ? (offline.pendingCount > 0
              ? 'Bạn đang offline — dữ liệu có thể đã cũ, ${offline.pendingCount} thao tác sẽ gửi khi có mạng'
              : 'Bạn đang offline — đang hiển thị dữ liệu đã lưu')
        : offline.isSyncing
        ? 'Đang đồng bộ ${offline.pendingCount} thao tác…'
        : '${offline.pendingCount} thao tác chờ đồng bộ';

    return Material(
      color: !offline.isOnline
          ? AppColors.dangerRed
          : AppColors.onboardingLightBlue,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                offline.isOnline
                    ? Icons.cloud_upload_outlined
                    : Icons.cloud_off_outlined,
                size: 18,
                color: !offline.isOnline
                    ? Colors.white
                    : AppColors.textPrimary(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: !offline.isOnline
                        ? Colors.white
                        : AppColors.textPrimary(context),
                  ),
                ),
              ),
              if (!offline.isOnline || offline.pendingCount > 0)
                TextButton(
                  onPressed: offline.isSyncing
                      ? null
                      : () => ref.read(offlineProvider.notifier).refreshConnectivity(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    offline.isOnline ? 'Thử lại' : 'Kiểm tra mạng',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: !offline.isOnline
                          ? Colors.white
                          : AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
