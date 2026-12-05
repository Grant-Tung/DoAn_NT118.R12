import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/travel_book_provider.dart';
import '../data/travel_book_models.dart';

/// Sách ảnh du lịch (Travel book, đặc tả §4.12): dựng trang từ trip
/// (bìa + thống kê + từng ngày + kỷ niệm), xem trước, xuất PDF.
/// Các trang đã lưu được tải từ server (`GET /book/pages`) nên đồng bộ
/// đa thiết bị, không còn chỉ giữ local.
class TravelBookScreen extends ConsumerWidget {
  const TravelBookScreen({super.key, this.tripId});

  /// Nếu có tripId: màn hình mở với nút "Tạo sách từ chuyến này".
  final String? tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(travelBookProvider);
    final trips = ref.watch(tripListProvider);
    final trip = tripId == null
        ? null
        : trips.cast<Trip?>().firstWhere(
            (t) => t?.id == tripId,
            orElse: () => null,
          );
    final stats = state.book?.stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Sách ảnh du lịch')),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.book == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (state.error != null) ...[
                Text(
                  state.error!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
                const SizedBox(height: 8),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sách ảnh của bạn',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        stats == null
                            ? 'Chưa có thống kê.'
                            : '${stats.days} chuyến · ${stats.places} điểm check-in · ${stats.cities} thành phố',
                        style: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (trip != null) ...[
                FilledButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () async {
                          await ref
                              .read(travelBookProvider.notifier)
                              .createFromTrip(trip);
                          if (context.mounted) {
                            showTopAppToast(
                              context,
                              'Đã tạo sách ảnh từ "${trip.title}"',
                            );
                          }
                        },
                  icon: const Icon(Icons.auto_stories_outlined),
                  label: Text('Tạo sách từ "${trip.title}"'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () async {
                          final path = await ref
                              .read(travelBookProvider.notifier)
                              .exportPdf(trip);
                          if (context.mounted) {
                            showTopAppToast(
                              context,
                              path == null
                                  ? 'Xuất PDF thất bại'
                                  : 'Đã xuất PDF (${(ref.read(travelBookProvider).lastPdfSize / 1024).toStringAsFixed(0)} KB): $path',
                            );
                          }
                        },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Xuất PDF'),
                ),
                const SizedBox(height: 12),
              ],
              // Hướng 3: mở bằng ?tripId=... mà trip không tồn tại thì báo
              // rõ thay vì im lặng hiện sách chung chung như trước đây.
              if (tripId != null &&
                  trip == null &&
                  !ref.watch(tripListLoadingProvider))
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Không tìm thấy chuyến đi này — mở từ tab Kỷ niệm của '
                    'một chuyến đi để tạo sách ảnh.',
                    style: TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),
              if (state.pages.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      trip == null
                          ? 'Mở từ tab Kỷ niệm của một chuyến đi để tạo sách ảnh.'
                          : 'Chưa có trang nào. Nhấn "Tạo sách" để dựng từ chuyến đi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                )
              else ...[
                Text(
                  'Các trang (${state.pages.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                ...state.pages.map(
                  (p) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.auto_stories),
                      title: Text(_pageTitle(p)),
                      subtitle: Text(
                        '${p.slots.length} ô · layout ${p.layout}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openPagePreview(context, p),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _pageTitle(TravelBookPage p) {
    final first = p.slots.firstOrNull;
    if (p.layout == 'cover') return first?.title ?? 'Trang bìa';
    if (p.layout == 'stats') return 'Thống kê chuyến đi';
    if (p.layout == 'day') return first?.title ?? 'Ngày';
    if (p.layout == 'memories') return 'Kỷ niệm';
    return first?.title ?? 'Trang sách';
  }

  void _openPagePreview(BuildContext context, TravelBookPage page) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        builder: (ctx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              _pageTitle(page),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 12),
            ...page.slots.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (s.image.isNotEmpty)
                      AppImage(path: s.image, height: 160),
                    if (s.image.isNotEmpty) const SizedBox(height: 6),
                    if (s.title.isNotEmpty)
                      Text(
                        s.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    if (s.subtitle.isNotEmpty) Text(s.subtitle),
                    if (s.value.isNotEmpty && s.type == 'stat')
                      Text(
                        s.value,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
