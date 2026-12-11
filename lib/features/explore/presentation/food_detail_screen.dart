import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/presentation/add_to_trip_sheet.dart';
import '../application/explore_provider.dart';
import '../application/saved_food.dart';
import '../data/explore_models.dart';
import '../data/mock_catalog.dart';

/// Chi tiết quán/món ăn (`/food/:id`): hero 16:9, thông tin quán,
/// thực đơn nổi bật, đánh giá khách và thanh đáy cố định
/// Lưu / Thêm vào chuyến / Chỉ đường.
///
/// Dữ liệu tra [MockCatalog.foodById] trước (đủ tags/giờ/giá/tọa độ),
/// không có thì fallback danh sách món của Explore.
class FoodDetailScreen extends ConsumerStatefulWidget {
  const FoodDetailScreen({super.key, required this.foodId});

  final String foodId;

  @override
  ConsumerState<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends ConsumerState<FoodDetailScreen> {
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final ids = await readSavedFoodIds();
    if (mounted) setState(() => _isSaved = ids.contains(widget.foodId));
  }

  FoodItem? _resolveFood() {
    final fromCatalog = MockCatalog.foodById(widget.foodId);
    if (fromCatalog != null) return fromCatalog;
    final foods = ref.watch(exploreProvider).foods;
    for (final f in foods) {
      if (f.id == widget.foodId) return f;
    }
    return foods.isNotEmpty ? foods.first : null;
  }

  Future<void> _toggleSave(FoodItem food) async {
    final nowSaved = await toggleSavedFood(ref, food);
    if (!mounted) return;
    setState(() => _isSaved = nowSaved);
    showTopAppToast(context, nowSaved ? 'Đã lưu quán' : 'Đã bỏ lưu quán');
  }

  Future<void> _addToTrip(FoodItem food) async {
    final added = await showAddToTripSheet(
      context,
      ref,
      title: food.name,
      category: 'Ăn uống',
      costVnd: food.priceMinVnd,
      time: food.tags.contains('Ăn đêm')
          ? '19:00'
          : food.tags.contains('Cà phê')
          ? '08:30'
          : '12:00',
    );
    if (added && mounted) {
      showTopAppToast(context, 'Đã thêm vào chuyến đi');
    }
  }

  void _directions(FoodItem food) {
    if (food.lat == 0 && food.lng == 0) {
      showTopAppToast(context, 'Quán chưa có tọa độ để chỉ đường');
      return;
    }
    context.go(
      '/map?lat=${food.lat}&lng=${food.lng}'
      '&label=${Uri.encodeComponent(food.name)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final food = _resolveFood();

    if (food == null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.of(context, 'foodDetailTitle'))),
        body: Center(child: Text(AppStrings.of(context, 'foodNotFound'))),
      );
    }

    final address = food.address.isNotEmpty ? food.address : food.placeName;
    final price = formatFoodPriceRange(food);
    final distance = formatDistanceKm(food.distanceKm);

    return Scaffold(
      backgroundColor: AppColors.surfaceBg(context),
      appBar: AppBar(
        title: Text(food.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.surfaceBg(context),
        foregroundColor: AppColors.textPrimary(context),
        elevation: 0,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            border: Border(top: BorderSide(color: AppColors.border(context))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('food_detail_save'),
                  onPressed: () => _toggleSave(food),
                  icon: Icon(
                    _isSaved ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                    color: _isSaved ? AppColors.accentPink : null,
                  ),
                  label: Text(
                    _isSaved ? 'Đã lưu' : AppStrings.of(context, 'save'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary(context),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const ValueKey('food_detail_add_to_trip'),
                  onPressed: () => _addToTrip(food),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    AppStrings.of(context, 'addToTrip'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accentPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('food_detail_directions'),
                  onPressed: () => _directions(food),
                  icon: const Icon(LucideIcons.map_pin, size: 18),
                  label: const Text(
                    'Chỉ đường',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary(context),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(path: food.image, borderRadius: 20),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: HeroGradient(height: 90),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Text(
                      food.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black45,
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.starAmber),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${food.rating.toStringAsFixed(1)} '
                    '(${formatDotCount(food.reviewCount)} đánh giá)'
                    ' · ${food.city}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ],
            ),
            if (food.tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final tag in food.tags)
                    Chip(
                      label: Text(tag),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            _InfoRow(icon: LucideIcons.map_pin, text: address),
            if (food.openHours.isNotEmpty || food.openLabel.isNotEmpty)
              _InfoRow(
                icon: Icons.schedule,
                text: [
                  if (food.openHours.isNotEmpty) food.openHours,
                  if (food.openLabel.isNotEmpty) food.openLabel,
                ].join(' · '),
              ),
            if (distance.isNotEmpty || price.isNotEmpty)
              _InfoRow(
                icon: Icons.payments_outlined,
                text: [
                  if (distance.isNotEmpty) 'Cách $distance',
                  if (price.isNotEmpty) price,
                ].join(' · '),
              ),
            if (food.menuItems.isNotEmpty) ...[
              const SizedBox(height: 18),
              _SectionTitle('Món nổi bật'),
              const SizedBox(height: 8),
              for (final item in food.menuItems)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatVnd(item.priceVnd),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (food.ingredients.isNotEmpty) ...[
              const SizedBox(height: 18),
              _SectionTitle(AppStrings.of(context, 'mainIngredients')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: food.ingredients
                    .map((e) => Chip(label: Text(e)))
                    .toList(),
              ),
            ],
            if (food.howToEat.isNotEmpty) ...[
              const SizedBox(height: 18),
              _SectionTitle(AppStrings.of(context, 'howToEnjoy')),
              const SizedBox(height: 6),
              Text(
                food.howToEat,
                style: TextStyle(
                  height: 1.45,
                  color: AppColors.textBody(context),
                ),
              ),
            ],
            if (food.regionalVariant.isNotEmpty) ...[
              const SizedBox(height: 18),
              _SectionTitle(AppStrings.of(context, 'regionalVariations')),
              const SizedBox(height: 6),
              Text(
                food.regionalVariant,
                style: TextStyle(
                  height: 1.45,
                  color: AppColors.textBody(context),
                ),
              ),
            ],
            const SizedBox(height: 18),
            _SectionTitle('Đánh giá của khách'),
            const SizedBox(height: 10),
            for (final review in _sampleReviews(food)) ...[
              _ReviewCard(review: review),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  /// 3 đánh giá mẫu tự nhiên, xoay theo id quán để mỗi quán một bộ khác.
  List<({String name, double rating, String text})> _sampleReviews(
    FoodItem food,
  ) {
    const pool = [
      (
        name: 'Minh Anh',
        rating: 5.0,
        text: 'Quán đông nhưng phục vụ nhanh, món ra nóng hổi. Giá hợp lý so với khu vực, mình sẽ quay lại.',
      ),
      (
        name: 'Tuấn Kiệt',
        rating: 4.5,
        text: 'Vị đậm đà, đúng kiểu địa phương. Đi buổi tối hơi phải chờ bàn một chút nhưng đáng.',
      ),
      (
        name: 'Thu Hằng',
        rating: 4.5,
        text: 'Không gian sạch sẽ, nhân viên thân thiện. Món nổi bật của quán rất đáng thử.',
      ),
      (
        name: 'Đức Huy',
        rating: 4.0,
        text: 'Ăn ngon, khẩu phần vừa đủ. Gửi xe gần quán tiện, chỉ mong quán mở muộn hơn chút nữa.',
      ),
      (
        name: 'Phương Linh',
        rating: 5.0,
        text: 'Được bạn giới thiệu và không thất vọng chút nào. Nước chấm pha rất vừa miệng.',
      ),
    ];
    final start = food.id.hashCode.abs() % pool.length;
    return [for (var i = 0; i < 3; i++) pool[(start + i) % pool.length]];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 16,
        color: AppColors.textPrimary(context),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textBody(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final ({String name, double rating, String text}) review;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primarySoftBg(context),
                child: Text(
                  review.name.characters.first,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  review.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              const Icon(
                Icons.star_rounded,
                size: 16,
                color: AppColors.starAmber,
              ),
              const SizedBox(width: 3),
              Text(
                review.rating.toStringAsFixed(1),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            review.text,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textBody(context),
            ),
          ),
        ],
      ),
    );
  }
}
