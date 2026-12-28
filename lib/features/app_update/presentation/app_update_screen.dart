import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../application/app_update_provider.dart';
import '../data/app_update_models.dart';

/// Màn hình kiểm tra cập nhật.
/// So sánh version app đang chạy với `minVersion` từ server
/// (`GET /v1/api/public/configs`). Backend không trả link kho ứng dụng
/// hay "latest version", nên chỉ phân biệt được 2 trạng thái: đã mới
/// nhất (theo minVersion) / bắt buộc cập nhật — và không có nút tải về
/// giả (chỉ hướng dẫn cập nhật từ nguồn đã cài đặt).
class AppUpdateScreen extends ConsumerWidget {
  const AppUpdateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateProvider);
    final check = state.check;

    return Scaffold(
      appBar: AppBar(title: const Text('Kiểm tra cập nhật')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(appUpdateProvider.notifier).check(),
        child: ListView(
          // Luôn cuộn được (kể cả khi nội dung vừa khít màn ngang)
          // và đệm đáy gồm safe area + khoảng thở để nút "Kiểm tra
          // lại" không bị cắt sát đáy khi xoay ngang.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (state.isLoading && check == null)
              const Center(child: CircularProgressIndicator())
            else if (check != null) ...[
              _VersionRow(
                label: 'Phiên bản hiện tại',
                value: check.currentVersion.isEmpty
                    ? 'Không rõ'
                    : check.currentVersion,
              ),
              const SizedBox(height: 8),
              _VersionRow(
                label: 'Phiên bản tối thiểu yêu cầu',
                value: check.minVersion.isEmpty
                    ? 'Server chưa công bố'
                    : check.minVersion,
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
                    Row(
                      children: [
                        Icon(
                          switch (check.status) {
                            UpdateStatus.upToDate =>
                              Icons.check_circle_outline,
                            UpdateStatus.updateRequired =>
                              Icons.system_update_outlined,
                            UpdateStatus.unknown => Icons.help_outline,
                          },
                          color: check.status == UpdateStatus.updateRequired
                              ? Colors.orange
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            switch (check.status) {
                              UpdateStatus.upToDate =>
                                'Bạn đang dùng phiên bản mới nhất',
                              UpdateStatus.updateRequired =>
                                'Có bản cập nhật bắt buộc',
                              UpdateStatus.unknown =>
                                'Chưa kiểm tra được cập nhật',
                            },
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      switch (check.status) {
                        UpdateStatus.upToDate =>
                          'Phiên bản hiện tại đáp ứng phiên bản tối thiểu '
                              'mà server yêu cầu.',
                        UpdateStatus.updateRequired =>
                          'Phiên bản hiện tại thấp hơn phiên bản tối thiểu '
                              'server yêu cầu. Hãy cập nhật app từ nguồn bạn '
                              'đã cài đặt (file APK / kho nội bộ). Server '
                              'không cung cấp link tải về.',
                        UpdateStatus.unknown =>
                          check.error ??
                          'Không lấy được phiên bản tối thiểu từ server.',
                      },
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (check.announcement != null &&
                  check.announcement!.trim().isNotEmpty) ...[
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
                        'Thông báo từ server',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(check.announcement!),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: state.isLoading
                      ? null
                      : () => ref.read(appUpdateProvider.notifier).check(),
                  child: const Text('Kiểm tra lại'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
