import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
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

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(marketplaceProvider);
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
                        'để xem lại sau.',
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
                  Text(
                    'Tổng giỏ: ${formatVndShort(state.cartTotalVnd)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    child: const Text('Đóng'),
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
