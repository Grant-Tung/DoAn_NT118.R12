import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../application/moderation_provider.dart';
import '../data/report_models.dart';

/// Lịch sử báo cáo của tôi.
/// LƯU Ý: backend chỉ có `POST /v1/api/reports`, KHÔNG có endpoint liệt
/// kê/tra cứu trạng thái xử lý, nên danh sách này chỉ lưu trên thiết bị
/// và trạng thái luôn là "Đã gửi" (chưa có cách biết đã xử lý hay chưa).
class MyReportsScreen extends ConsumerWidget {
  const MyReportsScreen({super.key});

  String _targetLabel(SubmittedReport r) {
    final typeLabel = switch (r.targetType) {
      'post' => 'Bài đăng',
      'place' => 'Địa điểm',
      'comment' => 'Bình luận',
      'user' => 'Người dùng',
      'review' => 'Đánh giá',
      _ => r.targetType,
    };
    if (r.targetLabel.isEmpty) return '$typeLabel · ${r.targetId}';
    return '$typeLabel · ${r.targetLabel}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(moderationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo của tôi')),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(moderationProvider.notifier).loadMyReports(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Server chưa có cách tra cứu trạng thái xử lý báo '
                      'cáo, nên danh sách này chỉ lưu trên thiết bị và '
                      'luôn hiển thị "Đã gửi".',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (state.isLoading)
              const Center(child: CircularProgressIndicator())
            else if (state.myReports.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: Text('Bạn chưa gửi báo cáo nào.'),
                ),
              )
            else
              for (final r in state.myReports)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(_targetLabel(r)),
                    subtitle: Text(
                      '${r.reasonLabel}'
                      '${r.detail.isEmpty ? '' : ' — ${r.detail}'}\n'
                      '${r.createdAt.day}/${r.createdAt.month}/${r.createdAt.year}',
                    ),
                    isThreeLine: true,
                    trailing: const Chip(label: Text('Đã gửi')),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
