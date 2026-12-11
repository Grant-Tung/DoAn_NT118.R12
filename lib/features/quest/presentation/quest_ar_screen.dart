import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';

/// Màn hình chế độ AR của Quest.
///
/// Chế độ AR đang được phát triển nên màn này giải thích ngắn gọn và
/// gợi ý chơi quest bằng quét QR tại checkpoint thay thế.
class QuestArScreen extends StatelessWidget {
  const QuestArScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quest AR')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                children: [
                  Icon(LucideIcons.box, size: 56, color: AppColors.primary),
                  SizedBox(height: 12),
                  Text(
                    'Chế độ AR chưa khả dụng',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Vì sao chưa có AR?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '• Chế độ AR đang được phát triển cho các quest tại địa điểm.\n'
              '• Trong lúc chờ, bạn vẫn chơi được quest bằng cách quét mã '
              'QR tại các checkpoint.',
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Chơi quest bằng cách khác:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Quét mã QR tại địa điểm checkpoint. Mở một quest trong '
              'danh sách rồi bấm “Quét QR”.',
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(LucideIcons.list, size: 18),
              label: const Text('Quay lại danh sách Quest'),
            ),
          ],
        ),
      ),
    );
  }
}
