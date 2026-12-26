import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../marketplace/data/marketplace_models.dart';
import '../data/mock_catalog.dart';

/// Mở Google Maps bên ngoài để chỉ đường tới một gợi ý.
///
/// TravelPlanner chỉ gợi ý vui chơi/lưu trú, không hỗ trợ đặt chỗ;
/// việc di chuyển bàn giao cho Google Maps.
Future<void> openGoogleMapsDirections(
  BuildContext context,
  String query,
) async {
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
  );
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && context.mounted) {
    showTopAppToast(context, 'Không mở được Google Maps, thử lại sau.');
  }
}

/// Gợi ý vui chơi & lưu trú: tour/hoạt động và khách sạn chỉ để tham
/// khảo thông tin, không có đặt chỗ/thanh toán trong app.
class SuggestionsScreen extends StatefulWidget {
  const SuggestionsScreen({super.key});

  @override
  State<SuggestionsScreen> createState() => _SuggestionsScreenState();
}

class _SuggestionsScreenState extends State<SuggestionsScreen> {
  static const _cities = ['Tất cả', 'Hà Nội', 'Huế', 'Đà Lạt'];
  String _city = 'Tất cả';

  List<MarketplaceItem> _filter(List<MarketplaceItem> items) =>
      _city == 'Tất cả' ? items : items.where((i) => i.city == _city).toList();

  @override
  Widget build(BuildContext context) {
    final activities = _filter(MockCatalog.tours);
    final stays = _filter(MockCatalog.hotels);
    return Scaffold(
      appBar: AppBar(title: const Text('Gợi ý vui chơi & lưu trú')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            'Các hoạt động và nơi lưu trú được gợi ý để bạn tham khảo '
            'khi lên lịch trình. TravelPlanner không hỗ trợ đặt chỗ.',
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final city in _cities)
                ChoiceChip(
                  label: Text(city),
                  selected: _city == city,
                  onSelected: (_) => setState(() => _city = city),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const _SectionTitle('Hoạt động vui chơi'),
          const SizedBox(height: 10),
          for (final item in activities) _SuggestionCard(item: item),
          const SizedBox(height: 12),
          const _SectionTitle('Lưu trú gợi ý'),
          const SizedBox(height: 10),
          for (final item in stays) _SuggestionCard(item: item),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
  );
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.item});

  final MarketplaceItem item;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/suggestion/${item.id}'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppImage(path: item.image, width: 104, height: 104),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.type} · ${item.city}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.star,
                          size: 16,
                          color: AppColors.starAmber,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item.rating.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Giá tham khảo ${formatDotCount(item.priceVnd)}đ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                      ],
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

/// Chi tiết một gợi ý: thông tin tham khảo + nút Chỉ đường.
/// Không có hành động đặt chỗ/thanh toán.
class SuggestionDetailScreen extends StatelessWidget {
  const SuggestionDetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final item = MockCatalog.marketplaceItems
        .where((i) => i.id == itemId)
        .firstOrNull;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gợi ý')),
        body: const Center(child: Text('Không tìm thấy gợi ý này.')),
      );
    }
    final isStay = item.type == 'Khách sạn';
    return Scaffold(
      appBar: AppBar(title: Text(isStay ? 'Lưu trú gợi ý' : 'Hoạt động gợi ý')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: AppImage(
              path: item.image,
              width: double.infinity,
              borderRadius: 16,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              Chip(
                label: Text(item.type),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                label: Text(item.city),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.star, size: 18, color: AppColors.starAmber),
              const SizedBox(width: 4),
              Text(
                item.rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Giá tham khảo ${formatDotCount(item.priceVnd)}đ'
                  '${isStay ? '/đêm' : ''}',
                  style: TextStyle(color: AppColors.textSecondary(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isStay
                ? 'Nơi lưu trú được nhiều du khách chọn khi đến ${item.city}. '
                      'Giá chỉ để tham khảo khi lập ngân sách chuyến đi; '
                      'TravelPlanner không hỗ trợ đặt phòng.'
                : 'Hoạt động vui chơi được gợi ý tại ${item.city}. '
                      'Giá chỉ để tham khảo khi lập ngân sách chuyến đi; '
                      'TravelPlanner không hỗ trợ đặt vé.',
          ),
          const SizedBox(height: 8),
          Text(
            'Nguồn gợi ý: ${item.partnerName}',
            style: TextStyle(color: AppColors.textSecondary(context)),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => openGoogleMapsDirections(
                context,
                '${item.title} ${item.city}',
              ),
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Chỉ đường'),
            ),
          ),
        ],
      ),
    );
  }
}
