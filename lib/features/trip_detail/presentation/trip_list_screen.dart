import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';

class TripListScreen extends ConsumerWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripListProvider);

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
      body: trips.isEmpty
          ? const Center(child: Text('Chưa có chuyến đi nào'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: trips.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final t = trips[i];
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/trips/${t.id}'),
                    contentPadding: const EdgeInsets.all(14),
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      child: const Icon(
                        LucideIcons.map,
                        color: AppColors.primary,
                      ),
                    ),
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
                );
              },
            ),
    );
  }
}
