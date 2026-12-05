import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/marketplace_provider.dart';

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
          ...filtered.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppImage(
                    path: item.image.isNotEmpty
                        ? item.image
                        : AppImages.travelPlan,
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
                            Text(
                              '${item.city} · ${item.rating} ★',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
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
                        Row(
                          children: [
                            Text(
                              formatVndShort(item.priceVnd),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppColors.primary,
                              ),
                            ),
                            const Spacer(),
                            if (item.isKlook)
                              OutlinedButton(
                                onPressed: () => showTopAppToast(
                                  context,
                                  'Mở liên kết Klook (Mock)',
                                ),
                                child: const Text('Klook'),
                              ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () {
                                ref
                                    .read(marketplaceProvider.notifier)
                                    .addToCart(item);
                                showTopAppToast(
                                  context,
                                  'Đã thêm vào giỏ hàng',
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accentPink,
                              ),
                              child: const Text('Đặt chỗ'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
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
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('Giỏ hàng đang trống')),
                  )
                else ...[
                  ...state.cart.map(
                    (e) => ListTile(
                      title: Text(e.item.title),
                      subtitle: Text(formatVndShort(e.item.priceVnd)),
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
