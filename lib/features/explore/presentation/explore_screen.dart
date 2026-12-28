import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../application/explore_provider.dart';
import '../data/explore_models.dart';

/// Màn hình Khám phá: chip Ăn gì tối nay? / Gợi ý lộ trình / Đi uống / Hỏi Grunt,
/// Điểm đến quanh {city}, Đặc sản {city} có gì ngon?, Hoạt động quanh {city},
/// và nút "Bản đồ" nổi ở dưới để quay lại Bản đồ.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchCtrl = TextEditingController();
  static const _cities = ['Hà Nội', 'Đà Lạt', 'Huế', 'Tất cả'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(exploreProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceBg(context),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: () => ref.read(exploreProvider.notifier).load(),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  0,
                  10,
                  0,
                  AppColors.shellBottomPadding +
                      MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  // Header: thành phố + tìm địa điểm + chuông
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        PopupMenuButton<String>(
                          initialValue: explore.selectedCity,
                          onSelected: (c) =>
                              ref.read(exploreProvider.notifier).selectCity(c),
                          itemBuilder: (_) => _cities
                              .map(
                                (c) => PopupMenuItem(value: c, child: Text(c)),
                              )
                              .toList(),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.cardBg(context),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: AppColors.border(context),
                              ),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  explore.selectedCity,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 18,
                                  color: AppColors.textPrimary(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.cardBg(context),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: AppColors.border(context),
                              ),
                            ),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => ref
                                  .read(exploreProvider.notifier)
                                  .setSearchQuery(v),
                              decoration: InputDecoration(
                                hintText: 'Tìm địa điểm',
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary(context),
                                ),
                                prefixIcon: Icon(
                                  Icons.search,
                                  size: 20,
                                  color: AppColors.textSecondary(context),
                                ),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const NotificationBellButton(size: 44),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Chip Ăn gì tối nay? / Gợi ý lộ trình / Đi uống / Hỏi Grunt
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        AppFilterChip(
                          icon: LucideIcons.moon,
                          label: 'Ăn gì tối nay?',
                          onTap: () => context.push(
                            '/foods?tag=${Uri.encodeComponent('Ăn đêm')}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppFilterChip(
                          icon: LucideIcons.route,
                          label: 'Gợi ý lộ trình',
                          onTap: () => context.push('/ai-trip'),
                        ),
                        const SizedBox(width: 8),
                        AppFilterChip(
                          icon: LucideIcons.coffee,
                          label: 'Đi uống',
                          onTap: () => ref
                              .read(exploreProvider.notifier)
                              .setSearchQuery('Đồ uống'),
                        ),
                        const SizedBox(width: 8),
                        AppFilterChip(
                          icon: LucideIcons.sparkles,
                          label: 'Hỏi Grunt',
                          onTap: () => context.go('/chat'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionHeader(
                    title: 'Điểm đến quanh ${explore.selectedCity}',
                    onTap: () => context.push('/search'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 212,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: explore.places.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final p = explore.places[i];
                        return _ExploreCard(
                          image: p.image,
                          title: p.originalName ?? p.name,
                          rating: p.rating,
                          reviewCount: p.reviewCount,
                          subtitle: p.address,
                          isSaved: p.isSaved,
                          onTap: () => context.push('/place/${p.id}'),
                          onBookmark: () {
                            ref
                                .read(exploreProvider.notifier)
                                .toggleSavePlace(p.id);
                            showTopAppToast(
                              context,
                              p.isSaved ? 'Đã bỏ lưu' : 'Đã thêm',
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionHeader(
                    title: 'Đặc sản ${explore.selectedCity} có gì ngon?',
                    onTap: () => context.push('/search'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 212,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: explore.foods.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final FoodItem f = explore.foods[i];
                        return _ExploreCard(
                          image: f.image,
                          title: f.name,
                          rating: f.rating,
                          reviewCount: f.reviewCount,
                          subtitle: f.placeName,
                          onTap: () => context.push('/food/${f.id}'),
                          onBookmark: () => showTopAppToast(context, 'Đã thêm'),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionHeader(
                    title: 'Hoạt động quanh ${explore.selectedCity}',
                    onTap: () => context.push('/suggestions'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    // 212 như hai hàng card phía trên: 200 làm card tràn
                    // đáy 2px (ảnh 118 + tiêu đề + sao + phụ đề 2 dòng).
                    height: 212,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      children: [
                        _ExploreCard(
                          image: AppImages.hanoiPuppet,
                          title: 'Thang Long Water Puppet Show Ticket in Hanoi',
                          rating: 4.5,
                          reviewCount: 3300,
                          subtitle: 'Gợi ý vui chơi · Hà Nội',
                          onTap: () => context.push('/suggestions'),
                          onBookmark: () => showTopAppToast(context, 'Đã thêm'),
                        ),
                        const SizedBox(width: 12),
                        _ExploreCard(
                          image: AppImages.hanoiOld,
                          title: 'Hanoi Sightseeing Double-Decker Bus Ticket',
                          rating: 4.3,
                          reviewCount: 2500,
                          subtitle: 'Gợi ý vui chơi · Hà Nội',
                          onTap: () => context.push('/suggestions'),
                          onBookmark: () => showTopAppToast(context, 'Đã thêm'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Nút "Bản đồ" nổi
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: Center(
                child: Material(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(24),
                  elevation: 6,
                  shadowColor: Colors.black26,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => context.pop(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.map,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Bản đồ',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
          CircleIconButton(icon: Icons.arrow_forward, size: 32, onTap: onTap),
        ],
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard({
    required this.image,
    required this.title,
    required this.rating,
    required this.reviewCount,
    required this.subtitle,
    required this.onTap,
    required this.onBookmark,
    this.isSaved = false,
  });

  final String image;
  final String title;
  final double rating;
  final int reviewCount;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onBookmark;
  final bool isSaved;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 168,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                // Chạm ảnh -> xem ảnh toàn màn hình; chạm phần còn lại
                // của card vẫn mở màn chi tiết như cũ.
                GestureDetector(
                  onTap: () => openPhotoViewer(
                    context,
                    PhotoViewerArgs(
                      images: [image],
                      placeName: title,
                      placeRating: rating,
                      placeReviewCount: reviewCount,
                      placeThumb: image,
                    ),
                  ),
                  child: AppImage(
                    path: image,
                    width: 168,
                    height: 118,
                    borderRadius: 16,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onBookmark,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context)
                            .withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isSaved ? Icons.bookmark : Icons.bookmark_border,
                        size: 18,
                        color: isSaved
                            ? AppColors.accentPink
                            : AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 2),
            RatingText(
              rating: rating,
              count: formatDotCount(reviewCount),
              size: 12.5,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
