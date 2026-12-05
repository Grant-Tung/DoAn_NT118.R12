import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'moments_strip.dart';

/// Tab "Bạn bè" trong Feed (Hình 14.8): chip lọc riêng ("Chuyến đi" hồng mặc định),
/// Top tích cực tuần này + Pengoo empty state.
class FriendsTab extends ConsumerStatefulWidget {
  const FriendsTab({super.key});

  @override
  ConsumerState<FriendsTab> createState() => _FriendsTabState();
}

class _FriendsTabState extends ConsumerState<FriendsTab> {
  int _selectedFilter = 0;

  /// Nút × ở "Top tích cực tuần này" (Hình 14.8) ẩn cả dải xếp hạng.
  bool _showTopActive = true;

  static const _filters = [
    'Chuyến đi',
    'Nhà hàng',
    'Đồ uống',
    'Tham quan',
    'Lưu trú',
  ];

  static const List<IconData> _filterIcons = [
    Icons.route_outlined,
    Icons.restaurant,
    Icons.local_drink_outlined,
    Icons.place_outlined,
    Icons.bed_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final topActive = ref.watch(feedProvider).topActive;

    return SkyBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            FilterChipRow(
              labels: _filters,
              icons: _filterIcons,
              selectedIndex: _selectedFilter,
              onSelected: (i) => setState(() => _selectedFilter = i),
            ),
            const SizedBox(height: 20),
            // Khoảnh khắc bạn bè (P1-12): bài đăng + check-in mới của người
            // tôi theo dõi, qua GET /following/moments.
            const MomentsStrip(),
            const SizedBox(height: 20),
            if (_showTopActive) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Top tích cực tuần này',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      icon: Icon(
                        Icons.search,
                        color: AppColors.textPrimary(context),
                      ),
                      onPressed: () => context.push('/search'),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      icon: Icon(
                        Icons.close,
                        color: AppColors.textPrimary(context),
                      ),
                      onPressed: () =>
                          setState(() => _showTopActive = false),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: topActive.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) {
                    final entry = topActive[i];
                    return _LeaderboardCard(
                      entry: entry,
                      onFollowTap: () => ref
                          .read(feedProvider.notifier)
                          .toggleFollowTopUser(entry.id),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 48),
            const Center(child: PengooMascot(size: 116)),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Bạn bè chưa có bài nào',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Những người bạn theo dõi chưa chia sẻ check-in hay lịch trình công khai. Theo dõi thêm người để tab này có nội dung.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeaderboardCard extends StatelessWidget {
  const _LeaderboardCard({required this.entry, required this.onFollowTap});

  final TopActiveUser entry;
  final VoidCallback onFollowTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '#${entry.rank}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.starAmber,
              ),
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: onFollowTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AppAvatar(
                  imagePath: entry.avatar,
                  name: entry.name,
                  color: entry.avatarColor,
                  radius: 36,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: entry.isFollowing
                          ? AppColors.greenPin
                          : AppColors.accentPink,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.cardBg(context),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      entry.isFollowing ? Icons.check : Icons.add,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${entry.checkinCount} check-in',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
