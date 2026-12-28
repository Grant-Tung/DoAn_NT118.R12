import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';
import '../data/trip_repository.dart';

class TripListScreen extends ConsumerWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripListProvider);
    // danh sách tải async — đang tải thì spinner, tải lỗi thì
    // màn lỗi + thử lại; trước đây cả 2 trường hợp đều hiện "Chưa có
    // chuyến đi nào" (empty state giả).
    final isLoading = ref.watch(tripListLoadingProvider);
    final loadError = ref.watch(tripListErrorProvider);

    final showingSamples = trips.isEmpty &&
        loadError == OfflineTripDataUnavailable.message;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.of(context, 'yourTrips')),
        actions: [
          IconButton(
            tooltip: AppStrings.of(context, 'refreshLabel'),
            icon: const Icon(Icons.refresh),
            onPressed: isLoading
                ? null
                : () => ref.read(tripListProvider.notifier).load(),
          ),
          TextButton.icon(
            onPressed: showingSamples
    ? null
    : () => context.push('/trips/join'),
            icon: const Icon(LucideIcons.ticket, size: 16),
            label: Text(AppStrings.of(context, 'enterCode')),
          ),
        ],
      ),
      floatingActionButton: showingSamples
          ? null
          : FloatingActionButton.extended(
        onPressed: () => context.push('/trips/create'),
        backgroundColor: AppColors.accentPink,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.route),
        label: Text(AppStrings.of(context, 'createTrip')),
      ),
      body: showingSamples
          ? _buildOfflineSamples(ref)
          : _buildBody(context, ref, trips, isLoading, loadError),
    );
  }

  Widget _buildOfflineSamples(WidgetRef ref) {
    final samples = MockTripRepository().offlineSamples;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Mất kết nối mạng. Đang xem dữ liệu mẫu dự phòng. '
              'Dữ liệu này chỉ để xem và không đồng bộ lên máy chủ.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () =>
              ref.read(tripListProvider.notifier).load(),
          icon: const Icon(Icons.refresh),
          label: const Text('Kết nối lại'),
        ),
        for (final trip in samples)
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.cloud_off),
              title: Text('[Mẫu] ${trip.title}'),
              subtitle: Text(
                'Ngân sách: ${formatVndExact(trip.budgetLimitVnd)}',
              ),
              children: [
                ListTile(
                  title: const Text('Điểm đến'),
                  subtitle: Text(trip.destinations.join(', ')),
                ),
                ListTile(
                  title: const Text('Tổng chi tiêu mẫu'),
                  subtitle: Text(
                    formatVndExact(trip.totalExpenseVnd),
                  ),
                ),
                for (final expense in trip.expenses)
                  ListTile(
                    title: Text(expense.title),
                    subtitle: Text(expense.category),
                    trailing: Text(
                      formatVndExact(expense.amountVnd),
                    ),
                  ),
              ],
            ),
          ),
      ],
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
              Text(loadError,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.read(tripListProvider.notifier).load(),
                child: Text(AppStrings.of(context, 'retry')),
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
                Text(
                  AppStrings.of(context, 'noTripsYet'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.of(context, 'createFirstTripSub'),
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
