import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/application/review_provider.dart';
import '../../explore/data/mock_catalog.dart';
import '../../explore/data/review_repository.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'feed_review_card.dart';
import 'post_card.dart';

/// Feed (tab Home): một dòng hoạt động duy nhất của bạn bè, gồm bài
/// review địa điểm/món ăn/trải nghiệm trộn xen kẽ lịch trình được chia
/// sẻ. Không còn tab Bạn bè hay khối Sự kiện trong Feed; hai tính năng
/// đó vẫn giữ dữ liệu/logic ở nơi khác. Không có nút "Đăng bài" (đăng
/// bài đi qua tab Profile), nhưng bài người dùng tự đăng vẫn hiện đầu
/// Feed để demo không bị mất bài.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  int _filterIndex = -1; // -1 = không chip nào được chọn mặc định

  static const _filters = [
    'Chuyến đi',
    'Nhà hàng',
    'Đồ uống',
    'Tham quan',
    'Lưu trú',
  ];

  static const List<IconData> _filterIcons = [
    Icons.route,
    Icons.restaurant,
    Icons.local_drink,
    Icons.account_balance,
    Icons.bed,
  ];

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(feedProvider);
    final selectedCat = _filterIndex >= 0 ? _filters[_filterIndex] : null;
    // Chỉ giữ hoạt động bạn bè: review có địa điểm + điểm đánh giá,
    // hoặc lịch trình chia sẻ. Status tự do của bạn bè bị loại; bài
    // usr_ của chính người dùng là ngoại lệ để không mất bài vừa đăng.
    final posts = feedState.posts.where((post) {
      if (!_isFeedActivity(post)) return false;
      if (selectedCat == null) return true;
      if (post.id.startsWith('usr_')) return post.category == selectedCat;
      return post.isTripShare
          ? selectedCat == 'Chuyến đi'
          : post.category == selectedCat;
    }).toList();
    final myReviews =
        ref.watch(myReviewsProvider).value ?? const <PlaceReview>[];
    final reviews = _mergeReviews(myReviews, feedState.reviews)
        .where(
          (review) =>
              selectedCat == null || _reviewCategory(review) == selectedCat,
        )
        .toList();

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            Expanded(
              child: Column(
                children: [
                  FilterChipRow(
                    labels: _filters,
                    icons: _filterIcons,
                    selectedIndex: _filterIndex,
                    onSelected: (i) => setState(
                      () => _filterIndex = _filterIndex == i ? -1 : i,
                    ),
                    leadingIcon: Icons.send,
                    onLeadingTap: () => setState(() => _filterIndex = -1),
                  ),
                  const SizedBox(height: 16),
                  // Đang tải lại khi đã có bài: thanh loading mảnh dưới
                  // chip lọc (giữ nguyên 2px để layout không nhảy).
                  SizedBox(
                    height: 2,
                    child: feedState.isRefreshing
                        ? const LinearProgressIndicator(minHeight: 2)
                        : null,
                  ),
                  // Tải lại lỗi khi đã có bài: banner lỗi + thử lại,
                  // bài cũ vẫn hiển thị phía dưới.
                  if (feedState.error != null && feedState.posts.isNotEmpty)
                    _buildInlineErrorBanner(context, feedState.error!),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => ref.read(feedProvider.notifier).load(),
                      child: _buildFeedBody(context, feedState, posts, reviews),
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

  /// Đánh giá của mình mới nhất đứng trước trong nhóm đánh giá; bản cũ
  /// trong state bị loại để xóa/sửa review không hiện trùng.
  List<PlaceReview> _mergeReviews(
    List<PlaceReview> mine,
    List<PlaceReview> feedReviews,
  ) {
    final seen = <String>{};
    return [
      for (final review in mine)
        if (seen.add(review.id)) review,
      for (final review in feedReviews)
        if (!review.isMine && seen.add(review.id)) review,
    ];
  }

  static bool _isFeedActivity(FeedPost post) {
    if (post.id.startsWith('usr_')) return true;
    if (post.isTripShare) return (post.tripId ?? '').isNotEmpty;
    final hasScore =
        post.rating > 0 ||
        post.foodScore > 0 ||
        post.priceScore > 0 ||
        post.spaceScore > 0 ||
        post.serviceScore > 0;
    return post.placeName.trim().isNotEmpty &&
        post.category != 'Chuyến đi' &&
        hasScore;
  }

  static String _reviewCategory(PlaceReview review) {
    final place = MockCatalog.placeById(review.placeId);
    final category = place?.category ?? '';
    return switch (category) {
      'Nhà hàng' || 'Đồ uống' || 'Lưu trú' => category,
      _ => 'Tham quan',
    };
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Feed',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
          CircleIconButton(
            icon: Icons.search,
            onTap: () => context.push('/search'),
          ),
          const SizedBox(width: 10),
          // Chuông kèm badge số thông báo chưa đọc.
          const NotificationBellButton(),
        ],
      ),
    );
  }

  /// Chọn nội dung vùng bài viết theo trạng thái tải.
  ///
  /// Dùng `feedState.posts` để quyết định skeleton / màn lỗi, giữ nguyên
  /// hành vi tải và thử lại như trước.
  Widget _buildFeedBody(
    BuildContext context,
    FeedState feedState,
    List<FeedPost> posts,
    List<PlaceReview> reviews,
  ) {
    // Đang tải lần đầu (chưa có bài): skeleton — provider giữ tối thiểu
    // 600ms để skeleton kịp hiện rõ thay vì tắt ngay khi mạng nhanh.
    if (feedState.isLoading && feedState.posts.isEmpty) {
      return _buildFeedSkeleton(context);
    }
    // Tải lỗi mà chưa có bài nào: màn lỗi có nút thử lại — không hiện
    // màn trống im lặng ("Chưa có bài đăng") như trước.
    if (feedState.error != null && feedState.posts.isEmpty) {
      return _buildFeedError(context, feedState.error!);
    }
    return _buildFeedList(context, posts, reviews);
  }

  /// Màn lỗi khi tải bài thất bại và chưa có bài nào. Cuộn được để kéo
  /// refresh vẫn hoạt động ngay cả từ màn lỗi.
  Widget _buildFeedError(BuildContext context, String message) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        24,
        64,
        24,
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Icon(
          Icons.cloud_off_outlined,
          size: 56,
          color: AppColors.textSecondary(context),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton(
            onPressed: () => ref.read(feedProvider.notifier).load(),
            child: const Text('Thử lại'),
          ),
        ),
      ],
    );
  }

  /// Banner lỗi gọn khi tải lại thất bại nhưng bài cũ vẫn còn: hiện lỗi +
  /// nút thử lại mà không che danh sách.
  Widget _buildInlineErrorBanner(BuildContext context, String message) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 18,
            color: AppColors.dangerRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: AppColors.dangerRed),
            ),
          ),
          TextButton(
            onPressed: () => ref.read(feedProvider.notifier).load(),
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedSkeleton(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 28),
      itemBuilder: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBox(width: 40, height: 40, borderRadius: 20),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 120, height: 14, borderRadius: 7),
                  const SizedBox(height: 6),
                  SkeletonBox(width: 80, height: 11, borderRadius: 6),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          SkeletonBox(width: double.infinity, height: 220, borderRadius: 16),
        ],
      ),
    );
  }

  /// Trộn ổn định: bài của mình đầu tiên, sau đó cứ hai hoạt động
  /// review (bài review của bạn bè và thẻ PlaceReview xen nhau) thì
  /// tới một lịch trình chia sẻ. Không dồn hết review rồi hết chuyến.
  List<Object> _mixFeedItems(List<FeedPost> posts, List<PlaceReview> reviews) {
    final ownPosts = posts.where((p) => p.id.startsWith('usr_')).toList();
    final tripPosts = posts
        .where((p) => !p.id.startsWith('usr_') && p.isTripShare)
        .toList();
    final reviewPosts = posts
        .where((p) => !p.id.startsWith('usr_') && !p.isTripShare)
        .toList();

    final reviewActivities = <Object>[];
    var reviewPostIndex = 0;
    var reviewIndex = 0;
    while (reviewPostIndex < reviewPosts.length ||
        reviewIndex < reviews.length) {
      if (reviewPostIndex < reviewPosts.length) {
        reviewActivities.add(reviewPosts[reviewPostIndex++]);
      }
      if (reviewIndex < reviews.length) {
        reviewActivities.add(reviews[reviewIndex++]);
      }
    }

    final items = <Object>[...ownPosts];
    var activityIndex = 0;
    var tripIndex = 0;
    while (activityIndex < reviewActivities.length ||
        tripIndex < tripPosts.length) {
      for (var i = 0; i < 2 && activityIndex < reviewActivities.length; i++) {
        items.add(reviewActivities[activityIndex++]);
      }
      if (tripIndex < tripPosts.length) {
        items.add(tripPosts[tripIndex++]);
      }
    }
    return items;
  }

  Widget _buildFeedList(
    BuildContext context,
    List<FeedPost> posts,
    List<PlaceReview> reviews,
  ) {
    final items = _mixFeedItems(posts, reviews);
    if (items.isEmpty) {
      // Luôn cuộn được để kéo-refresh hoạt động cả khi danh sách rỗng.
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          32,
          16,
          AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          AppImage(
            path: AppImages.travelPlan,
            width: double.infinity,
            height: 190,
            borderRadius: 16,
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Chưa có review hoặc lịch trình chia sẻ',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Kéo xuống để tải lại hoặc chọn chip lọc khác.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 28),
      itemBuilder: (_, i) {
        final item = items[i];
        if (item is PlaceReview) {
          return FadeSlideIn(
            delay: Duration(milliseconds: i == 0 ? 0 : 60),
            child: FeedReviewCard(
              review: item,
              onTap: item.placeId.isEmpty
                  ? null
                  : () => context.push('/place/${item.placeId}'),
            ),
          );
        }
        final post = item as FeedPost;
        return FadeSlideIn(
          delay: Duration(milliseconds: i == 0 ? 0 : 60),
          child: PostCard(
            post: post,
            onTap: () => context.push('/home/post/${post.id}'),
            onTripTap: post.tripId == null
                ? null
                : () => context.push('/shared-trip/${post.tripId}'),
            onLike: () => ref.read(feedProvider.notifier).toggleLike(post.id),
            onComment: () => context.push('/home/post/${post.id}'),
            onHide: () => ref.read(feedProvider.notifier).hidePost(post.id),
            onBookmark: () {
              ref.read(feedProvider.notifier).toggleSave(post.id);
              showTopAppToast(context, post.isSaved ? 'Đã bỏ lưu' : 'Đã thêm');
            },
          ),
        );
      },
    );
  }
}
