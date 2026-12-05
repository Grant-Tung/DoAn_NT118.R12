import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';

class TripListScreen extends ConsumerWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripListProvider);
    // Hướng 3: danh sách tải async — đang tải thì spinner, tải lỗi thì
    // màn lỗi + thử lại; trước đây cả 2 trường hợp đều hiện "Chưa có
    // chuyến đi nào" (empty state giả).
    final isLoading = ref.watch(tripListLoadingProvider);
    final loadError = ref.watch(tripListErrorProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chuyến đi của bạn'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/trips/join'),
            icon: const Icon(LucideIcons.ticket, size: 16),
            label: const Text('Nhập mã'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trips/create'),
        backgroundColor: AppColors.accentPink,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.route),
        label: const Text('Tạo lịch trình'),
      ),
      body: _buildBody(context, ref, trips, isLoading, loadError),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    List<Trip> trips,
    bool isLoading,
    String? loadError,
  ) {
    if (isLoading && trips.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (loadError != null && trips.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Không tải được danh sách chuyến đi.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.read(tripListProvider.notifier).load(),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }
    return trips.isEmpty
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppImage(
                  path: AppImages.travelPlan,
                  width: 220,
                  height: 140,
                  borderRadius: 16,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Chưa có chuyến đi nào',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tạo lịch trình đầu tiên của bạn để bắt đầu khám phá.',
                  style: TextStyle(
                    color: AppColors.textSecondary(context),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          )
        : _buildList(trips);
  }

  Widget _buildList(List<Trip> trips) {
    return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: trips.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final t = trips[i];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push('/trips/${t.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppImage(
                          path: t.coverImage.isNotEmpty
                              ? t.coverImage
                              : AppImages.travelPlan,
                          width: double.infinity,
                          height: 150,
                        ),
                        ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          title: Text(
                            t.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          subtitle: Text(
                            '${t.dateRangeLabel} · ${t.dayCount} ngày · ${t.activities.length} hoạt động\nTổng: ${formatVndShort(t.totalExpenseVnd)}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(LucideIcons.chevron_right),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
  }
}
