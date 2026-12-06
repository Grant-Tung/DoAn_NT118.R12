import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/travel_book_provider.dart';
import '../data/travel_book_models.dart';
import 'travel_book_reader_screen.dart';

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
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                SkeletonBox(width: double.infinity, height: 96),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 48),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 72),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 72),
              ],
            );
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: () =>
                        ref.read(travelBookProvider.notifier).load(),
                    child: const Text('Thử lại'),
                  ),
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
                              'Đã tạo sách ảnh.',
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
                if (state.pages.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () => _openReader(context, 0),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Đọc sách'),
                  ),
                if (state.pages.isNotEmpty) const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () => _exportPdf(context, ref, trip),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Xuất PDF'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () => _exportDocx(context, ref, trip),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Xuất DOCX'),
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
                  child: AppEmptyState(
                    icon: Icons.auto_stories_outlined,
                    title: 'Chưa có sách ảnh',
                    subtitle: trip == null
                        ? 'Mở từ tab Kỷ niệm của một chuyến đi để tạo sách ảnh.'
                        : 'Chưa có trang nào. Nhấn "Tạo sách" để dựng từ chuyến đi.',
                    actionLabel: trip == null
                        ? null
                        : 'Tạo sách từ "${trip.title}"',
                    onAction: trip == null
                        ? null
                        : () async {
                            await ref
                                .read(travelBookProvider.notifier)
                                .createFromTrip(trip);
                            if (context.mounted) {
                              showTopAppToast(
                                context,
                                'Đã tạo sách ảnh.',
                              );
                            }
                          },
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
                ...state.pages.asMap().entries.map(
                  (entry) {
                    final p = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const Icon(Icons.auto_stories),
                        title: Text(_pageTitle(p)),
                        subtitle: Text(
                          '${p.slots.length} ô · layout ${p.layout}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openReader(context, entry.key),
                      ),
                    );
                  },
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

  void _openReader(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TravelBookReaderScreen(initialPage: index),
      ),
    );
  }

  /// Xuất DOCX qua server (`POST /book/export-docx`) rồi chia sẻ qua
  /// `share_plus` (cùng flow với PDF). Chế độ demo (Mock, không có
  /// server) trả null — báo rõ "chưa khả dụng" thay vì bấm chết.
  Future<void> _exportDocx(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final path = await ref.read(travelBookProvider.notifier).exportDocx(trip);
    if (!context.mounted) return;
    if (path == null) {
      showTopAppToast(
        context,
        'Xuất DOCX chưa khả dụng ở chế độ demo — cần kết nối server.',
      );
      return;
    }
    final sizeKb = (ref.read(travelBookProvider).lastDocxSize / 1024)
        .toStringAsFixed(0);
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path)], subject: 'Sách ảnh ${trip.title}'),
      );
      if (context.mounted) {
        showTopAppToast(context, 'Đã xuất DOCX ($sizeKb KB)');
      }
    } catch (_) {
      if (context.mounted) {
        showTopAppToast(context, 'Đã lưu DOCX ($sizeKb KB) vào thư mục tạm.');
      }
    }
  }

  /// Xuất PDF rồi chia sẻ qua `share_plus` (cùng flow với màn Xuất lịch
  /// trình). Nếu không chia sẻ được (vd: không có app nhận file) thì file
  /// PDF vẫn đã ghi xong — báo đường dẫn để user tự mở.
  Future<void> _exportPdf(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final path = await ref.read(travelBookProvider.notifier).exportPdf(trip);
    if (!context.mounted) return;
    if (path == null) {
      showTopAppToast(context, 'Xuất PDF thất bại');
      return;
    }
    final sizeKb = (ref.read(travelBookProvider).lastPdfSize / 1024)
        .toStringAsFixed(0);
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path)], subject: 'Sách ảnh ${trip.title}'),
      );
      if (context.mounted) {
        showTopAppToast(context, 'Đã xuất PDF ($sizeKb KB)');
      }
    } catch (_) {
      if (context.mounted) {
        showTopAppToast(context, 'Đã lưu PDF ($sizeKb KB) vào thư mục tạm.');
      }
    }
  }
}
