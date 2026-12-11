import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/data/trip_models.dart' show formatVndExact;
import '../application/booking_provider.dart';
import '../data/booking_models.dart';
import 'booking_success_screen.dart';

/// "Đơn đặt của tôi": mọi đơn sự kiện/khách sạn/tour/đơn hàng đã đặt,
/// mới nhất trước, đọc từ local (`tp_v1_bookings`).
///
/// Chạm một thẻ mở chi tiết đơn kèm QR ([BookingSuccessScreen] với
/// `isNew: false`). Kéo xuống để tải lại.
class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(bookingsProvider);
    try {
      await ref.read(bookingsProvider.future);
    } catch (_) {
      // Lỗi đã hiện ở trạng thái error của provider, kéo lại vẫn thử tiếp.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(bookingsProvider);
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.screenBg(context),
        foregroundColor: AppColors.textPrimary(context),
        elevation: 0,
        title: const Text(
          'Đơn đặt của tôi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: bookingsAsync.when(
            loading: () => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 160),
                Center(child: CircularProgressIndicator()),
                SizedBox(height: 14),
                Center(child: Text('Đang tải đơn đặt...')),
              ],
            ),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 120),
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppColors.textSecondary(context),
                ),
                const SizedBox(height: 14),
                Text(
                  'Không tải được đơn đặt',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Dữ liệu đơn đặt trên máy đang gặp trục trặc. '
                  'Thử tải lại nhé.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: FilledButton(
                    onPressed: () => ref.invalidate(bookingsProvider),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Thử lại'),
                  ),
                ),
              ],
            ),
            data: (bookings) {
              if (bookings.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 90),
                    AppEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Chưa có đơn đặt nào',
                      subtitle:
                          'Đơn sự kiện, khách sạn, tour và Marketplace '
                          'bạn đặt sẽ hiện ở đây kèm mã QR.',
                      actionLabel: 'Khám phá Marketplace',
                      onAction: () => context.push('/marketplace'),
                    ),
                  ],
                );
              }
              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                itemCount: bookings.length,
                itemBuilder: (context, index) =>
                    _BookingCard(record: bookings[index]),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.record});

  final BookingRecord record;

  IconData get _kindIcon => switch (record.kind) {
    BookingKind.event => Icons.celebration_outlined,
    BookingKind.hotel => Icons.hotel_outlined,
    BookingKind.tour => Icons.tour_outlined,
    BookingKind.order => Icons.shopping_bag_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);
    final subtitle = [
      record.kindLabel,
      if (record.city.isNotEmpty) record.city,
      if (record.partnerName.isNotEmpty) record.partnerName,
    ].join(' • ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  BookingSuccessScreen(record: record, isNew: false),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        record.status,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (record.image.isNotEmpty)
                      AppImage(
                        path: record.image,
                        width: 58,
                        height: 58,
                        borderRadius: AppColors.imageRadius,
                      )
                    else
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftBg(context),
                          borderRadius: BorderRadius.circular(
                            AppColors.imageRadius,
                          ),
                        ),
                        child: Icon(
                          _kindIcon,
                          size: 27,
                          color: AppColors.primaryFilled,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${formatBookingDate(record.date)}'
                            ' • Số lượng ${record.quantity}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Tổng cộng',
                      style: TextStyle(fontSize: 13, color: textSecondary),
                    ),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        formatVndExact(record.totalVnd),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryFilled,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 19, color: textSecondary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
