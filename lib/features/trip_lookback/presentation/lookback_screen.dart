import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/lookback_provider.dart';

/// Nhìn lại chuyến đi đã qua (module `trip_lookback`, đặc tả §2.2 #19).
///
/// Thiết kế (Đã tự quyết — xem MEMORY.md §28): danh sách các trip có
/// endDate trong quá khứ, xếp mới nhất trước; mỗi trip hiện tóm tắt
/// (tổng chi, số ngày, điểm đến, ảnh kỷ niệm) + chạm để xem chi tiết.
/// Dữ liệu lấy từ `GET /trips` đã có — không thêm endpoint mới; không
/// có endpoint sao-theo-trip nên không hiện "sao đã nhận".
class LookbackScreen extends ConsumerWidget {
  const LookbackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final past = ref.watch(pastTripsProvider);
    final isLoading = ref.watch(tripListLoadingProvider);
    final error = ref.watch(tripListErrorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Nhìn lại chuyến đi')),
      body: Builder(
        builder: (context) {
          if (isLoading && past.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (error != null && past.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      error,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          ref.read(tripListProvider.notifier).load(),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (past.isEmpty) {
            return const Center(
              child: AppEmptyState(
                icon: Icons.history_outlined,
                title: 'Chưa có chuyến đi nào đã qua',
                subtitle:
                    'Khi một chuyến đi kết thúc, tóm tắt của nó sẽ hiện ở '
                    'đây — tổng chi, điểm đến và ảnh kỷ niệm.',
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: past.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final trip = past[index];
              return _LookbackCard(trip: trip);
            },
          );
        },
      ),
    );
  }
}

class _LookbackCard extends StatelessWidget {
  const _LookbackCard({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final cover = trip.coverImage.isNotEmpty
        ? trip.coverImage
        : (trip.galleryImages.isNotEmpty ? trip.galleryImages.first : '');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/lookback/${trip.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cover.isNotEmpty)
              AppImage(path: cover, width: double.infinity, height: 140),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trip.dateRangeLabel,
                    style: TextStyle(
                      color: AppColors.textSecondary(context),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(
                        Icons.calendar_today_outlined,
                        '${trip.dayCount} ngày',
                      ),
                      _Chip(
                        Icons.payments_outlined,
                        formatVndExact(trip.totalExpenseVnd),
                      ),
                      _Chip(
                        Icons.place_outlined,
                        '${trip.destinations.length} điểm đến',
                      ),
                      if (trip.galleryImages.isNotEmpty ||
                          trip.memoryLabels.isNotEmpty)
                        _Chip(
                          Icons.photo_library_outlined,
                          '${trip.galleryImages.length + trip.memoryLabels.length} kỷ niệm',
                        ),
                    ],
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

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
