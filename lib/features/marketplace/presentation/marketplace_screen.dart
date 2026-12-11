import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../booking/application/booking_provider.dart';
import '../../booking/data/booking_models.dart';
import '../../booking/presentation/booking_confirm_sheet.dart';
import '../../explore/data/review_repository.dart';
import '../../feed/data/feed_models.dart' show rotatingPhotoFor;
import '../../trip_detail/data/trip_models.dart';
import '../application/marketplace_provider.dart';
import '../data/marketplace_models.dart';
import 'marketplace_chat_screen.dart';

/// Thành phố chính có chip lọc riêng; 'Khác' gom mọi thành phố còn
/// lại trong catalog (Quảng Ninh, Hội An...).
const _mainCities = ['Hà Nội', 'Huế', 'Đà Lạt'];
const _cityFilters = ['Tất cả', 'Hà Nội', 'Huế', 'Đà Lạt', 'Khác'];
const _typeFilters = ['Tất cả', 'Khách sạn', 'Hoạt động'];

bool _matchesCity(MarketplaceItem item, String filterCity) {
  if (filterCity == 'Tất cả') return true;
  if (filterCity == 'Khác') return !_mainCities.contains(item.city);
  return item.city == filterCity;
}

DateTime _tomorrow() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + 1);
}

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(marketplaceProvider);
    // Đơn đặt local (tp_v1_bookings) — nguồn duy nhất cho mục
    // 'Đơn đặt của tôi', thay hotelBookings/activityBookings/orders cũ.
    final bookingsAsync = ref.watch(bookingsProvider);
    final bookings = bookingsAsync.value ?? const <BookingRecord>[];
    final filtered = state.catalog.where((i) {
      final matchesType =
          state.filterType == 'Tất cả' || i.type == state.filterType;
      return matchesType && _matchesCity(i, state.filterCity);
    }).toList();
    final hasActiveFilter =
        state.filterType != 'Tất cả' || state.filterCity != 'Tất cả';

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
                tooltip: 'Giỏ hàng',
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
          // Lọc thành phố (Tất cả/Hà Nội/Huế/Đà Lạt/Khác) kết hợp
          // lọc loại (Tất cả/Khách sạn/Hoạt động).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _cityFilters.map((c) {
              return ChoiceChip(
                key: ValueKey('marketplace_city_$c'),
                label: Text(c),
                selected: state.filterCity == c,
                onSelected: (_) =>
                    ref.read(marketplaceProvider.notifier).setCity(c),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _typeFilters.map((t) {
              return ChoiceChip(
                key: ValueKey('marketplace_type_$t'),
                label: Text(t),
                selected: state.filterType == t,
                onSelected: (_) =>
                    ref.read(marketplaceProvider.notifier).setFilter(t),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          // skeleton đúng hình dạng card thật (ảnh 150 + 3 dòng)
          // thay cho spinner tròn — mẫu Apple HIG / Material: skeleton
          // giữ đúng bố cục để tránh nhảy layout khi tải xong.
          if (state.isLoading && state.catalog.isEmpty)
            ...List.generate(2, (_) => const _MarketplaceSkeletonCard())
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
                  : 'Không có sản phẩm khớp bộ lọc thành phố và loại '
                        'này. Thử xóa bộ lọc để xem toàn bộ danh mục.',
              actionLabel: hasActiveFilter ? 'Xóa bộ lọc' : 'Tải lại',
              onAction: hasActiveFilter
                  ? () => ref.read(marketplaceProvider.notifier).clearFilters()
                  : () => ref.read(marketplaceProvider.notifier).load(),
            ),
          ...filtered.indexed.map((entry) {
            final item = entry.$2;
            final isHotel = item.type == 'Khách sạn';
            return FadeSlideIn(
              delay: Duration(milliseconds: (entry.$1 % 5) * 60),
              child: Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppImage(
                      // không còn fallback chung 1 ảnh Nikon
                      // xoay vòng ảnh có sẵn theo id item.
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
                                // Chip lọc giữ chữ 'Hoạt động'; nhãn
                                // trên thẻ tour hiện 'Tour' cho gọn.
                                label: Text(
                                  isHotel ? 'Khách sạn' : 'Tour',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 6),
                              // mẫu Airbnb/Booking: sao + điểm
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
                          // các nút vượt bề ngang — nút xuống dòng
                          // dưới thay vì tràn; màn rộng vẫn 1 dòng.
                          // Giá KHÔNG ellipsis (phải hiện đúng số tiền).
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
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    key: ValueKey('chat_seller_${item.id}'),
                                    onPressed: () =>
                                        _openSellerChat(context, ref, item),
                                    icon: const Icon(
                                      LucideIcons.message_circle,
                                      size: 16,
                                    ),
                                    label: const Text('Chat người bán'),
                                  ),
                                  IconButton(
                                    key: ValueKey('add_to_cart_${item.id}'),
                                    tooltip: 'Thêm vào giỏ',
                                    onPressed: () =>
                                        _addToCart(context, ref, item),
                                    icon: const Icon(Icons.add_shopping_cart),
                                  ),
                                  FilledButton(
                                    key: ValueKey('book_${item.id}'),
                                    onPressed: () =>
                                        _openBooking(context, item),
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
          }),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Đơn đặt của tôi',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/bookings'),
                child: const Text('Xem tất cả'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (bookingsAsync.isLoading && bookings.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (bookingsAsync.hasError && bookings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Không tải được đơn đặt.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(bookingsProvider),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          else if (bookings.isEmpty)
            const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Chưa có đơn đặt nào',
              subtitle:
                  'Chọn "Đặt chỗ" ở một khách sạn hoặc tour, '
                  'hoặc thanh toán giỏ hàng để tạo đơn đầu tiên.',
            ),
          // Chỉ hiện vài đơn gần nhất; toàn bộ ở màn /bookings.
          ...bookings
              .take(3)
              .map(
                (b) => Card(
                  child: ListTile(
                    leading: Icon(
                      b.kind == BookingKind.hotel
                          ? LucideIcons.bed_double
                          : b.kind == BookingKind.tour
                          ? LucideIcons.ticket
                          : LucideIcons.receipt,
                    ),
                    title: Text(
                      b.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${b.code} · ${formatBookingDate(b.date)} · '
                      '${b.status}\n'
                      'Tổng: ${formatVndShort(b.totalVnd)}',
                    ),
                    isThreeLine: true,
                    trailing: b.kind == BookingKind.tour
                        ? TextButton(
                            onPressed: () => _openReviewSheet(context, ref, b),
                            child: const Text('Đánh giá'),
                          )
                        : null,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  /// Chat người bán: tạo/tái dùng hội thoại seller_<item.id> rồi mở
  /// màn hội thoại thật với đối tác của item.
  void _openSellerChat(
    BuildContext context,
    WidgetRef ref,
    MarketplaceItem item,
  ) {
    final conversation = ref
        .read(marketplaceProvider.notifier)
        .openSellerConversation(item);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MarketplaceChatDetailScreen(conversation: conversation),
      ),
    );
  }

  Future<void> _addToCart(
    BuildContext context,
    WidgetRef ref,
    MarketplaceItem item,
  ) async {
    await ref.read(marketplaceProvider.notifier).addToCart(item);
    if (!context.mounted) return;
    showTopAppToast(context, 'Đã thêm vào giỏ hàng');
  }

  /// Đặt chỗ qua BookingConfirmSheet dùng chung: khách sạn tính theo
  /// phòng/đêm, tour tính theo người; ngày mặc định là ngày mai.
  void _openBooking(BuildContext context, MarketplaceItem item) {
    final isHotel = item.type == 'Khách sạn';
    showBookingConfirmSheet(
      context,
      BookingDraft(
        kind: isHotel ? BookingKind.hotel : BookingKind.tour,
        itemId: item.id,
        title: item.title,
        unitPriceVnd: item.priceVnd,
        city: item.city,
        image: item.image.isNotEmpty ? item.image : rotatingPhotoFor(item.id),
        defaultDate: _tomorrow(),
        quantityLabel: isHotel ? 'Số phòng' : 'Số người',
        dateLabel: isHotel ? 'Ngày nhận phòng' : 'Ngày tham gia',
        unitLabel: isHotel ? 'phòng' : 'người',
        partnerName: item.partnerName,
        note: isHotel
            ? '1 đêm'
            : 'Vé điện tử kèm mã QR sau khi đặt thành công.',
        lines: const [],
      ),
    );
  }

  /// Đánh giá sau khi đi tour (targetType 'activity'), gắn với đơn
  /// đặt local kind tour.
  void _openReviewSheet(
    BuildContext context,
    WidgetRef ref,
    BookingRecord booking,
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
                'Đánh giá: ${booking.title}',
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
                    await ref
                        .read(reviewRepositoryProvider)
                        .createReview(
                          placeId: booking.itemId,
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
      isScrollControlled: true,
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
                    subtitle:
                        'Thêm khách sạn hoặc tour vào giỏ '
                        'để đặt chỗ.',
                    actionLabel: 'Đóng',
                    onAction: () => Navigator.pop(ctx),
                  )
                else ...[
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () {
                      // Chốt dữ liệu giỏ, đóng sheet giỏ trước rồi mở
                      // BookingConfirmSheet bằng context màn hình;
                      // đơn tạo xong (onCreated) thì xóa giỏ.
                      final entries = state.cart;
                      final total = state.cartTotalVnd;
                      Navigator.pop(ctx);
                      showBookingConfirmSheet(
                        context,
                        BookingDraft(
                          kind: BookingKind.order,
                          itemId: 'cart',
                          title: 'Đơn hàng Marketplace',
                          unitPriceVnd: total,
                          city: entries.first.item.city,
                          image: entries.first.item.image.isNotEmpty
                              ? entries.first.item.image
                              : rotatingPhotoFor(entries.first.item.id),
                          defaultDate: _tomorrow(),
                          quantityLabel: 'Số đơn',
                          dateLabel: 'Ngày đặt',
                          unitLabel: 'đơn',
                          partnerName: 'Marketplace',
                          note: '${entries.length} sản phẩm trong giỏ hàng.',
                          lines: [
                            for (final e in entries)
                              BookingLine(
                                itemId: e.item.id,
                                title: e.item.title,
                                quantity: e.quantity,
                                unitPriceVnd: e.item.priceVnd,
                                image: e.item.image.isNotEmpty
                                    ? e.item.image
                                    : rotatingPhotoFor(e.item.id),
                              ),
                          ],
                        ),
                        onCreated: (_) =>
                            ref.read(marketplaceProvider.notifier).clearCart(),
                      );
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
