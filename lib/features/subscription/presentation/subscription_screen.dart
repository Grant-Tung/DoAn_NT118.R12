import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/subscription_provider.dart';

/// Màn hình gói PRO (P2-3).
/// Server chỉ trả trạng thái hiện tại qua `GET /me/subscription`
/// (isPro / proUntil / proDaysLeft) — KHÔNG trả giá gói, danh sách quyền
/// lợi hay endpoint mua/nạp. Vì vậy màn này KHÔNG tự đặt giá hay quyền
/// lợi, và nút nâng cấp chỉ ghi rõ "chưa khả dụng" thay vì giả vờ thu tiền.
class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(subscriptionProvider);
    final summary = state.summary;

    return Scaffold(
      appBar: AppBar(title: const Text('Gói PRO')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(subscriptionProvider.notifier).load(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.workspace_premium_outlined,
                    size: 48,
                    color: summary?.isPro == true
                        ? Colors.amber
                        : AppColors.textSecondary(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    summary?.statusLabel ?? 'Đang tải...',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (summary?.isPro == true &&
                      summary?.proUntil != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Hết hạn: ${summary!.proUntil!.day}/${summary.proUntil!.month}/${summary.proUntil!.year}',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                  if (state.error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      state.error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mua gói PRO',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Backend hiện chưa có endpoint mua/nạp gói PRO và chưa '
                    'công bố giá hay danh sách quyền lợi, nên app chưa thể '
                    'bán gói PRO. Tính năng mua qua in-app purchase sẽ được '
                    'thêm khi server cung cấp giá và quyền lợi.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => showTopAppToast(
                        context,
                        'Mua gói PRO chưa khả dụng trong bản demo — '
                        'backend chưa có endpoint thanh toán.',
                      ),
                      child: const Text('Nâng cấp lên PRO'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
