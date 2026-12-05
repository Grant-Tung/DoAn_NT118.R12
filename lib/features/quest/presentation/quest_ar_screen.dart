import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';

/// Màn hình chế độ AR của Quest (P2-2).
///
/// KHÔNG phải AR thật: backend không có endpoint nào cho AR
/// (`QuestArMarker` / `QuestArObject` / `QuestArClip` chỉ tồn tại dưới dạng
/// tên model trích từ binary app gốc, không có route nào trả marker/object/
/// clip), và cũng không có ảnh/video thật nào về màn AR để đối chiếu.
/// Vì vậy màn này chỉ giải thích rõ lý do + gợi ý dùng quét QR thay thế
/// (QR đã làm thật ở P1-3), thay vì giả vờ có camera AR.
/// Xem MEMORY.md §16 (P2-B).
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
              '• Server chưa có endpoint trả marker/object/clip AR cho quest.\n'
              '• Chưa có ảnh hay video thật nào về màn AR của app gốc để '
              'đối chiếu, nên không thể dựng lại cho đúng.\n'
              '• Cần traffic capture thật hoặc ảnh chụp màn AR thì mới làm '
              'được — xem hướng dẫn bắt traffic API.',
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
              'Quét mã QR tại địa điểm checkpoint — tính năng này đã hoạt '
              'động thật (P1-3). Mở một quest trong danh sách rồi bấm '
              '“Quét QR”.',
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
