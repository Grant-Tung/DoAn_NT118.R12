import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/data/review_repository.dart';
import '../../feed/data/feed_models.dart' show rotatingPhotoFor;
import '../../trip_detail/data/trip_models.dart';
import '../application/marketplace_provider.dart';
import '../data/marketplace_models.dart';

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(marketplaceProvider);
    final filtered = state.catalog.where((i) {
      if (state.filterType == 'Tất cả') return true;
      return i.type == state.filterType;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Marketplace'),
        actions: [
          IconButton(
            onPressed: () => context.push('/marketplace/chat'),
            icon: const Icon(LucideIcons.message_circle),
            tooltip: 'Chat đối tác',
          ),
          Stack(
            alignment: Alignment.topRight,
            children: [
              IconButton(
                onPressed: () => _openCartSheet(context, ref),
                icon: const Icon(LucideIcons.shopping_cart),
              ),
              if (state.cartCount > 0)
                CircleAvatar(
                  radius: 9,
                  backgroundColor: AppColors.accentPink,
                  child: Text(
                    '${state.cartCount}',
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: ['Tất cả', 'Khách sạn', 'Hoạt động'].map((t) {
              return ChoiceChip(
                label: Text(t),
                selected: state.filterType == t,
                onSelected: (_) =>
                    ref.read(marketplaceProvider.notifier).setFilter(t),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          // Hướng 5: skeleton đúng hình dạng card thật (ảnh 150 + 3 dòng)
          // thay cho spinner tròn — mẫu Apple HIG / Material: skeleton
          // giữ đúng bố cục để tránh nhảy layout khi tải xong.
          if (state.isLoading && state.catalog.isEmpty)
            ...List.generate(
              2,
              (_) => const _MarketplaceSkeletonCard(),
            )
          else if (state.error != null && state.catalog.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(state.error!),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          ref.read(marketplaceProvider.notifier).load(),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          else if (filtered.isEmpty)
            AppEmptyState(
              icon: Icons.storefront_outlined,
              title: 'Chưa có sản phẩm nào',
              subtitle: state.catalog.isEmpty
                  ? 'Danh mục đang trống. Kéo xuống để tải lại.'
                  : 'Không có sản phẩm thuộc loại này. Thử bộ lọc khác.',
              actionLabel: 'Tải lại',
              onAction: () => ref.read(marketplaceProvider.notifier).load(),
            ),
          ...filtered.indexed.map(
            (entry) {
              final item = entry.$2;
              return FadeSlideIn(
                delay: Duration(milliseconds: (entry.$1 % 5) * 60),
                child: Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppImage(
                    // §6.2-9: không còn fallback chung 1 ảnh Nikon —
                    // xoay vòng ảnh thật theo id item.
                    path: item.image.isNotEmpty
                        ? item.image
                        : rotatingPhotoFor(item.id),
                    width: double.infinity,
                    height: 150,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Chip(
                              label: Text(
                                item.type,
                                style: const TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 6),
                            // Hướng 5 — mẫu Airbnb/Booking: sao + điểm
                            // nổi bật bằng RatingText (sao vàng + số đậm)
                            // thay vì chìm trong chuỗi xám "thành phố · 4.5 ★".
                            Expanded(
                              child: Text(
                                item.city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                            RatingText(rating: item.rating, size: 13),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Đối tác: ${item.partnerName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Wrap thay Row: màn hẹp (320px) giá dài +
                        // 2 nút vượt ~26px — nút xuống dòng dưới thay
                        // vì tràn; màn rộng vẫn 1 dòng như cũ. Giá
                        // KHÔNG ellipsis (phải hiện đúng số tiền).
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              formatVndExact(item.priceVnd),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppColors.primary,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (item.isKlook)
                                  OutlinedButton(
                                    onPressed: () => showTopAppToast(
                                      context,
                                      'Mở liên kết Klook (Mock)',
                                    ),
                                    child: const Text('Klook'),
                                  ),
                                if (item.isKlook)
                                  const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () =>
                                      _openBookingSheet(context, ref, item),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accentPink,
                                  ),
                                  child: const Text('Đặt chỗ'),
                                ),
                              ],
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
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Đơn đặt của tôi',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          if (state.hotelBookings.isEmpty &&
              state.activityBookings.isEmpty)
            const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Chưa có đơn đặt nào',
              subtitle: 'Chọn "Đặt chỗ" ở một khách sạn hoặc hoạt động '
                  'để đặt thật qua backend.',
            ),
          ...state.hotelBookings.map(
            (b) => Card(
              child: ListTile(
                leading: const Icon(LucideIcons.bed_double),
                title: Text(
                  b.hotelName.isNotEmpty ? b.hotelName : 'Khách sạn',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${b.checkIn} → ${b.checkOut} · ${b.rooms} phòng · ${b.guests} khách · ${b.status}',
                ),
                trailing: Text(
                  formatVndShort(b.totalVnd),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          ...state.activityBookings.map(
            (b) => Card(
              child: ListTile(
                leading: const Icon(LucideIcons.ticket),
                title: Text(
                  b.activityTitle.isNotEmpty ? b.activityTitle : 'Hoạt động',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${b.date} · x${b.quantity} · ${b.status}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatVndShort(b.totalVnd),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextButton(
                      onPressed: () => _openReviewSheet(context, ref, b),
                      child: const Text('Đánh giá'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Đơn hàng của tôi',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          ...state.orders.map(
            (o) => Card(
              child: ListTile(
                title: Text(
                  o.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${o.id} · ${o.dateLabel} · ${o.status}'),
                trailing: Text(
                  formatVndShort(o.totalVnd),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Sheet đặt thật: khách sạn chọn ngày nhận/trả + phòng/khách,
  /// hoạt động chọn ngày + số lượng. Gọi API, báo lỗi nếu thất bại.
  void _openBookingSheet(
    BuildContext context,
    WidgetRef ref,
    MarketplaceItem item,
  ) {
    final isHotel = item.type == 'Khách sạn';
    var checkIn = DateTime.now().add(const Duration(days: 1));
    var checkOut = DateTime.now().add(const Duration(days: 2));
    var rooms = 1;
    var guests = 2;
    var quantity = 1;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final nights = checkOut.difference(checkIn).inDays;
          final total = isHotel
              ? item.priceVnd * (nights > 0 ? nights : 1) * rooms
              : item.priceVnd * quantity;
          Future<void> pickDate(bool isCheckIn) async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: isCheckIn ? checkIn : checkOut,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked == null) return;
            setSheetState(() {
              if (isCheckIn) {
                checkIn = picked;
                if (!checkOut.isAfter(checkIn)) {
                  checkOut = checkIn.add(const Duration(days: 1));
                }
              } else {
                checkOut = picked;
              }
            });
          }

          String fmt(DateTime d) =>
              '${d.day}/${d.month}/${d.year}';
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Đặt: ${item.title}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 12),
                if (isHotel) ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => pickDate(true),
                          child: Text('Nhận phòng: ${fmt(checkIn)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => pickDate(false),
                          child: Text('Trả phòng: ${fmt(checkOut)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _StepperRow(
                    label: 'Số phòng',
                    value: rooms,
                    onChanged: (v) =>
                        setSheetState(() => rooms = v.clamp(1, 10)),
                  ),
                  _StepperRow(
                    label: 'Số khách',
                    value: guests,
                    onChanged: (v) =>
                        setSheetState(() => guests = v.clamp(1, 20)),
                  ),
                ] else ...[
                  OutlinedButton(
                    onPressed: () => pickDate(true),
                    child: Text('Ngày tham gia: ${fmt(checkIn)}'),
                  ),
                  const SizedBox(height: 8),
                  _StepperRow(
                    label: 'Số lượng',
                    value: quantity,
                    onChanged: (v) =>
                        setSheetState(() => quantity = v.clamp(1, 20)),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Tổng dự kiến: ${formatVndShort(total)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Consumer(
                  builder: (ctx, btnRef, _) {
                    final booking = btnRef.watch(
                      marketplaceProvider.select((s) => s.isBooking),
                    );
                    return FilledButton(
                      onPressed: booking
                          ? null
                          : () async {
                              final notifier = ref.read(
                                marketplaceProvider.notifier,
                              );
                              final ok = isHotel
                                  ? await notifier.bookHotel(
                                      hotelId: item.id,
                                      checkIn: checkIn
                                          .toIso8601String()
                                          .split('T')
                                          .first,
                                      checkOut: checkOut
                                          .toIso8601String()
                                          .split('T')
                                          .first,
                                      rooms: rooms,
                                      guests: guests,
                                    )
                                  : await notifier.bookActivity(
                                      activityId: item.id,
                                      date: checkIn
                                          .toIso8601String()
                                          .split('T')
                                          .first,
                                      quantity: quantity,
                                    );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (ok) {
                                showTopAppToast(context, 'Đặt chỗ thành công!');
                              } else {
                                showTopAppToast(
                                  context,
                                  'Đặt chỗ thất bại — thử lại sau.',
                                );
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      child: booking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Xác nhận đặt'),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Đánh giá sau khi dùng hoạt động (targetType 'activity').
  void _openReviewSheet(
    BuildContext context,
    WidgetRef ref,
    ActivityBooking booking,
  ) {
    var stars = 5;
    final textCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Đánh giá: ${booking.activityTitle}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final filled = i < stars;
                  return IconButton(
                    onPressed: () => setSheetState(() => stars = i + 1),
                    icon: Icon(
                      LucideIcons.star,
                      color: filled ? Colors.amber : Colors.grey,
                    ),
                  );
                }),
              ),
              TextField(
                controller: textCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Chia sẻ trải nghiệm của bạn...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  try {
                    await ref.read(reviewRepositoryProvider).createReview(
                      placeId: booking.activityId,
                      scores: {
                        'service': stars,
                        'space': stars,
                        'food': stars,
                        'price': stars,
                      },
                      text: textCtrl.text.trim(),
                      targetType: 'activity',
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    showTopAppToast(context, 'Cảm ơn bạn đã đánh giá!');
                  } catch (_) {
                    if (!ctx.mounted) return;
                    showTopAppToast(context, 'Gửi đánh giá thất bại.');
                  }
                },
                child: const Text('Gửi đánh giá'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCartSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final state = sheetRef.watch(marketplaceProvider);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Giỏ hàng',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
                const SizedBox(height: 10),
                if (state.cart.isEmpty)
                  AppEmptyState(
                    icon: Icons.shopping_cart_outlined,
                    title: 'Giỏ hàng đang trống',
                    subtitle: 'Thêm khách sạn hoặc hoạt động vào giỏ '
                        'để đặt chỗ.',
                    actionLabel: 'Đóng',
                    onAction: () => Navigator.pop(ctx),
                  )
                else ...[
                  ...state.cart.map(
                    (e) => ListTile(
                      title: Text(e.item.title),
                      subtitle: Text(formatVndExact(e.item.priceVnd)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => sheetRef
                                .read(marketplaceProvider.notifier)
                                .updateQty(e.item.id, -1),
                            icon: const Icon(LucideIcons.minus, size: 16),
                          ),
                          Text('${e.quantity}'),
                          IconButton(
                            onPressed: () => sheetRef
                                .read(marketplaceProvider.notifier)
                                .updateQty(e.item.id, 1),
                            icon: const Icon(LucideIcons.plus, size: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () {
                      sheetRef.read(marketplaceProvider.notifier).checkout();
                      Navigator.pop(ctx);
                      showTopAppToast(context, 'Đặt chỗ thành công!');
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    child: Text(
                      'Thanh toán ${formatVndShort(state.cartTotalVnd)}',
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton khớp đúng hình dạng card sản phẩm thật (ảnh 150 + tiêu đề +
/// 2 dòng phụ + hàng giá/nút) để lúc tải không nhảy layout.
class _MarketplaceSkeletonCard extends StatelessWidget {
  const _MarketplaceSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: double.infinity, height: 150, borderRadius: 0),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 220, height: 14),
                const SizedBox(height: 8),
                const SkeletonBox(width: 160, height: 14),
                const SizedBox(height: 8),
                const SkeletonBox(width: 120, height: 12),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    SkeletonBox(width: 90, height: 16),
                    SkeletonBox(width: 80, height: 36, borderRadius: 18),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Hàng tăng/giảm số lượng dùng trong sheet đặt chỗ.
class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label),
        const Spacer(),
        IconButton(
          onPressed: () => onChanged(value - 1),
          icon: const Icon(LucideIcons.minus, size: 16),
        ),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
        IconButton(
          onPressed: () => onChanged(value + 1),
          icon: const Icon(LucideIcons.plus, size: 16),
        ),
      ],
    );
  }
}
