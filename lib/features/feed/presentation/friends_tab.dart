import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../../explore/data/mock_catalog.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'moments_strip.dart';
import 'post_card.dart';

/// Tab "Bạn bè" trong Feed: chip lọc riêng ("Chuyến đi" hồng mặc định)
/// lọc nội dung thật của bạn bè theo nhóm, Top tích cực tuần này.
/// Empty state Grunt chỉ hiện khi nhóm đang chọn thật sự không có
/// nội dung nào.
class FriendsTab extends ConsumerStatefulWidget {
  const FriendsTab({super.key});

  @override
  ConsumerState<FriendsTab> createState() => _FriendsTabState();
}

class _FriendsTabState extends ConsumerState<FriendsTab> {
  int _selectedFilter = 0;

  /// Nút × ở "Top tích cực tuần này" ẩn cả dải xếp hạng.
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

  /// Bài của bạn bè: mọi bài trong feed trừ bài của chính mình
  /// (bài tự đăng `usr_*` / tài khoản demo Công Tùng).
  static bool _isFriendPost(FeedPost post) =>
      !post.id.startsWith('usr_') &&
      !post.authorHandle.contains('congtung') &&
      post.authorName != 'Công Tùng';

  /// Check-in lưu trú của bạn bè dựng từ khách sạn trong MockCatalog
  /// khi feed chưa có bài nhóm "Lưu trú": tác giả lấy vòng từ chính
  /// các bạn bè đang có bài trong feed để avatar/tên khớp nhau.
  List<FeedPost> _stayCheckins(List<FeedPost> friendPosts) {
    final authors = <String, FeedPost>{};
    for (final post in friendPosts) {
      authors.putIfAbsent(post.authorName, () => post);
    }
    final authorList = authors.values.toList();
    if (authorList.isEmpty) return const [];
    const captions = [
      'Phòng sạch, view đẹp, nhân viên thân thiện. Ở đây mấy hôm thấy rất đáng tiền, lần sau quay lại vẫn chọn chỗ này.',
      'Check-in nhanh, giường êm, bữa sáng ổn. Vị trí đi đâu cũng tiện, recommend cho ai đi nhóm bạn.',
      'Không gian yên tĩnh, decor xinh, chụp góc nào cũng đẹp. Giá này ở khu trung tâm là quá hợp lý.',
    ];
    const times = ['2 giờ trước', 'Hôm qua', '3 ngày trước'];
    return [
      for (var i = 0; i < MockCatalog.hotels.length && i < 3; i++)
        () {
          final hotel = MockCatalog.hotels[i];
          final author = authorList[i % authorList.length];
          return FeedPost(
            id: 'friend_stay_${hotel.id}',
            authorName: author.authorName,
            authorHandle: author.authorHandle,
            title: hotel.title,
            placeName: hotel.title,
            address: hotel.city,
            category: 'Lưu trú',
            createdAtLabel: times[i % times.length],
            caption:
                '${captions[i % captions.length]} '
                'Giá khoảng ${formatVndExact(hotel.priceVnd)}/đêm.',
            rating: hotel.rating,
            reviewCount: 120 + i * 47,
            foodScore: 0,
            priceScore: 5,
            spaceScore: 5,
            serviceScore: 4,
            likeCount: 8 + i * 5,
            comments: const [],
            accentColor: author.accentColor,
            images: [if (hotel.image.isNotEmpty) hotel.image],
            authorAvatar: author.authorAvatar,
          );
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(feedProvider);
    final topActive = feed.topActive;
    final friendPosts = feed.posts.where(_isFriendPost).toList();
    final selected = _filters[_selectedFilter];
    // Chip "Chuyến đi": các chuyến công khai bạn bè đã chia sẻ.
    // Các chip còn lại: bài/check-in của bạn bè đúng nhóm đó;
    // "Lưu trú" chưa có bài trong feed thì map từ khách sạn mẫu.
    final tripPosts = friendPosts
        .where((p) => p.isTripShare && (p.tripId?.isNotEmpty ?? false))
        .toList();
    var categoryPosts = friendPosts
        .where((p) => p.category == selected && !p.isTripShare)
        .toList();
    if (selected == 'Lưu trú' && categoryPosts.isEmpty) {
      categoryPosts = _stayCheckins(friendPosts);
    }
    final isTripFilter = _selectedFilter == 0;
    final hasContent = isTripFilter
        ? tripPosts.isNotEmpty
        : categoryPosts.isNotEmpty;
    final isLoading = feed.isLoading && feed.posts.isEmpty;

    return SkyBackground(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom:
              AppColors.shellBottomPadding +
              MediaQuery.paddingOf(context).bottom,
        ),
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
            // Khoảnh khắc bạn bè: bài đăng + check-in mới của người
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
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: Icon(
                        Icons.search,
                        color: AppColors.textPrimary(context),
                      ),
                      onPressed: () => context.push('/search'),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: Icon(
                        Icons.close,
                        color: AppColors.textPrimary(context),
                      ),
                      onPressed: () => setState(() => _showTopActive = false),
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
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                isTripFilter
                    ? 'Chuyến đi của bạn bè'
                    : 'Bạn bè check-in $selected',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (!hasContent)
              _FriendsEmptyState(filterLabel: selected)
            else if (isTripFilter)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var i = 0; i < tripPosts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 20),
                      _FriendTripCard(post: tripPosts[i]),
                    ],
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var i = 0; i < categoryPosts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 28),
                      PostCard(
                        post: categoryPosts[i],
                        // Bài check-in lưu trú dựng từ catalog khách sạn
                        // không có trang bài riêng: mở Marketplace
                        // (danh sách khách sạn/tour) để xem/đặt chỗ.
                        onTap: () =>
                            categoryPosts[i].id.startsWith('friend_stay_')
                            ? context.push('/marketplace')
                            : context.push('/home/post/${categoryPosts[i].id}'),
                        onLike: categoryPosts[i].id.startsWith('friend_stay_')
                            ? null
                            : () => ref
                                  .read(feedProvider.notifier)
                                  .toggleLike(categoryPosts[i].id),
                        onComment:
                            categoryPosts[i].id.startsWith('friend_stay_')
                            ? () => context.push('/marketplace')
                            : () => context.push(
                                '/home/post/${categoryPosts[i].id}',
                              ),
                        onBookmark:
                            categoryPosts[i].id.startsWith('friend_stay_')
                            ? null
                            : () {
                                ref
                                    .read(feedProvider.notifier)
                                    .toggleSave(categoryPosts[i].id);
                                showTopAppToast(
                                  context,
                                  categoryPosts[i].isSaved
                                      ? 'Đã bỏ lưu'
                                      : 'Đã thêm',
                                );
                              },
                        onHide: categoryPosts[i].id.startsWith('friend_stay_')
                            ? null
                            : () => ref
                                  .read(feedProvider.notifier)
                                  .hidePost(categoryPosts[i].id),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Empty state Grunt — chỉ hiện khi nhóm đang chọn không có nội dung.
class _FriendsEmptyState extends StatelessWidget {
  const _FriendsEmptyState({required this.filterLabel});

  final String filterLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          const Center(child: GruntMascot(size: 116)),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Bạn bè chưa có bài $filterLabel nào',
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
              'Những người bạn theo dõi chưa chia sẻ nội dung thuộc nhóm này. Thử chọn nhóm khác hoặc theo dõi thêm người nhé.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ chuyến công khai của bạn bè: ảnh bìa, tiêu đề, chủ trip,
/// ngày đi, số người và tổng chi động từ chuyến thật.
class _FriendTripCard extends ConsumerWidget {
  const _FriendTripCard({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripId = post.tripId!;
    // Tổng chi/ngày/số người lấy động từ chuyến công khai; đang tải
    // hoặc lỗi thì dùng số liệu sẵn trên bài chia sẻ.
    final trip = ref.watch(publicTripProvider(tripId)).value;
    final cover = (trip != null && trip.coverImage.isNotEmpty)
        ? trip.coverImage
        : (post.images.isNotEmpty ? post.images.first : '');
    final title = trip?.title ?? post.title;
    final dateLabel = trip?.dateRangeLabel ?? post.createdAtLabel;
    final memberCount = trip?.members.length ?? post.tripMembers ?? 1;
    final dayCount = trip?.dayCount ?? post.tripDays ?? 1;
    final totalVnd = trip?.totalExpenseVnd ?? 0;

    return GestureDetector(
      onTap: () => context.push('/shared-trip/$tripId'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppColors.cardRadius),
              ),
              child: AppImage(path: cover, width: double.infinity, height: 170),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      AppAvatar(
                        imagePath: post.authorAvatar,
                        name: post.authorName,
                        color: post.accentColor,
                        radius: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${post.authorName} · chủ trip',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _TripMeta(
                        icon: Icons.calendar_month_outlined,
                        label: dateLabel,
                      ),
                      _TripMeta(
                        icon: Icons.schedule_outlined,
                        label: '$dayCount ngày',
                      ),
                      _TripMeta(
                        icon: Icons.people_outline,
                        label: '$memberCount người',
                      ),
                      if (totalVnd > 0)
                        _TripMeta(
                          icon: Icons.payments_outlined,
                          label: 'Tổng chi ${formatVndTrieu(totalVnd)}',
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push('/shared-trip/$tripId'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.route, size: 18),
                      label: const Text(
                        'Xem lịch trình',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripMeta extends StatelessWidget {
  const _TripMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.accentPink),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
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
