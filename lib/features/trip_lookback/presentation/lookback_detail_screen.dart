import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../data/lookback_models.dart';

/// Chi tiết nhìn lại 1 trip đã qua: tóm tắt (tổng chi, số ngày, điểm
/// đến, thành viên), chi tiêu theo nhóm, ảnh kỷ niệm, ghi chú + nút
/// chia sẻ lại trip (link công khai, cùng mẫu share trip ở §24).
class LookbackDetailScreen extends ConsumerWidget {
  const LookbackDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripListProvider);
    final trip = trips.cast<Trip?>().firstWhere(
      (t) => t?.id == tripId,
      orElse: () => null,
    );
    final isLoading = ref.watch(tripListLoadingProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhìn lại chuyến đi'),
        actions: [
          if (trip != null)
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Chia sẻ lại trip',
              onPressed: () => _shareTrip(context, trip),
            ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (trip == null) {
            if (isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Không tìm thấy chuyến đi này — có thể nó đã bị xóa.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return _LookbackDetailBody(trip: trip);
        },
      ),
    );
  }

  Future<void> _shareTrip(BuildContext context, Trip trip) async {
    final link = 'https://onestudy.id.vn/goroute/trip/${trip.id}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: '${trip.title} — ${trip.dateRangeLabel}\n$link',
          subject: trip.title,
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: link));
      if (context.mounted) {
        showTopAppToast(context, 'Đã sao chép liên kết trip');
      }
    }
  }
}

class _LookbackDetailBody extends StatelessWidget {
  const _LookbackDetailBody({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final byCategory = expenseByCategory(trip);
    final cover = trip.coverImage.isNotEmpty
        ? trip.coverImage
        : (trip.galleryImages.isNotEmpty ? trip.galleryImages.first : '');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (cover.isNotEmpty)
          AppImage(
            path: cover,
            width: double.infinity,
            height: 180,
            borderRadius: 16,
          ),
        const SizedBox(height: 12),
        Text(
          trip.title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        const SizedBox(height: 4),
        Text(
          trip.dateRangeLabel,
          style: TextStyle(color: AppColors.textSecondary(context)),
        ),
        const SizedBox(height: 16),
        _StatsGrid(trip: trip),
        const SizedBox(height: 20),
        const _SectionTitle('Điểm đến'),
        const SizedBox(height: 8),
        if (trip.destinations.isEmpty)
          const Text('Chưa ghi điểm đến.')
        else
          ...trip.destinations.map(
            (d) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(d)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        const _SectionTitle('Chi tiêu theo nhóm'),
        const SizedBox(height: 8),
        if (byCategory.isEmpty)
          const Text('Chưa ghi khoản chi nào.')
        else
          ...byCategory.entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(e.key)),
                  Text(
                    formatVndExact(e.value),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        if (trip.memoryLabels.isNotEmpty || trip.galleryImages.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _SectionTitle('Ảnh kỷ niệm'),
          const SizedBox(height: 8),
          if (trip.galleryImages.isNotEmpty)
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: trip.galleryImages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => AppImage(
                  path: trip.galleryImages[i],
                  width: 96,
                  height: 96,
                  borderRadius: 12,
                ),
              ),
            ),
          if (trip.memoryLabels.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...trip.memoryLabels.map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $m'),
              ),
            ),
          ],
        ],
        if (trip.notes.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _SectionTitle('Ghi chú'),
          const SizedBox(height: 8),
          ...trip.notes.map(
            (n) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('• ${n.text}'),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Sao đã nhận: chưa có dữ liệu — server chưa có endpoint sao '
          'theo từng trip.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary(context),
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final stats = <(String, String)>[
      ('Số ngày', '${trip.dayCount}'),
      ('Tổng chi', formatVndExact(trip.totalExpenseVnd)),
      ('Mỗi người', formatVndExact(trip.perPersonVnd)),
      ('Thành viên', '${trip.members.length}'),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        // Đợt 4 — E3: 2.6 → 2.2 — ô 140px ở màn 320 chỉ cao 53.8px,
        // nội dung (padding 20 + 2 dòng ~38) tràn đáy 4.2px.
        childAspectRatio: 2.2,
      ),
      itemCount: stats.length,
      itemBuilder: (context, i) {
        final (label, value) = stats[i];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.textSecondary(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
