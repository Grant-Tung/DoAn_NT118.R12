import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/application/review_provider.dart';
import '../../explore/data/review_repository.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'feed_review_card.dart';
import 'post_card.dart';

/// Tín hiệu bấm lại tab Home khi đang ở tab Home: FeedScreen lắng nghe
/// để cuộn lên đầu và tải lại bảng tin.
final ValueNotifier<int> feedHomeReselectSignal = ValueNotifier<int>(0);

/// Feed (tab Home): một dòng hoạt động duy nhất của bạn bè, gồm bài
/// review địa điểm/món ăn/trải nghiệm trộn xen kẽ lịch trình được chia
/// sẻ. Không có hàng nút/chip lọc trên đầu — chỉ hiển thị newsfeed;
/// bấm lại nút Home ở thanh điều hướng để cuộn lên đầu và tải lại.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final _scrollController = ScrollController();
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    feedHomeReselectSignal.addListener(_onHomeReselected);
    // Polling nhẹ 5 giây: bài/review mới của người khác tự hiện
    // mà không cần realtime. Chỉ tải khi đang gần đầu danh sách
    // để không giật vị trí đang đọc dở; kéo xuống vẫn làm mới tay.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final nearTop =
          !_scrollController.hasClients || _scrollController.offset <= 80;
      if (nearTop) {
        ref.read(feedProvider.notifier).load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    feedHomeReselectSignal.removeListener(_onHomeReselected);
    _scrollController.dispose();
    super.dispose();
  }

  void _onHomeReselected() {
    if (!mounted) return;
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    ref.read(feedProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(feedProvider);
    // Chỉ giữ hoạt động bạn bè: review có địa điểm + điểm đánh giá,
    // hoặc lịch trình chia sẻ. Status tự do của bạn bè bị loại; bài
    // usr_ của chính người dùng là ngoại lệ để không mất bài vừa đăng.
    final posts = feedState.posts.where(_isFeedActivity).toList();
    final myReviews =
        ref.watch(myReviewsProvider).value ?? const <PlaceReview>[];
    final reviews = _mergeReviews(myReviews, feedState.reviews);

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            const SizedBox(height: 8),
            Expanded(
              child: Column(
                children: [
                  // Đang tải lại khi đã có bài: thanh loading mảnh
                  // (giữ nguyên 2px để layout không nhảy).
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

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppStrings.of(context, 'feed'),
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
  /// Dùng `feedState.posts` để quyết định màn đang tải / màn lỗi, giữ
  /// nguyên hành vi tải và thử lại như trước.
  Widget _buildFeedBody(
    BuildContext context,
    FeedState feedState,
    List<FeedPost> posts,
    List<PlaceReview> reviews,
  ) {
    // Đang tải lần đầu (chưa có bài): spinner + chữ đơn giản, không
    // skeleton shimmer và không chờ giả — có bài là hiện ngay.
    if (feedState.isLoading && feedState.posts.isEmpty) {
      return _buildFeedLoading(context);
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
            child: Text(AppStrings.of(context, 'retry')),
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
        color: AppColors.isDark(context)
            ? AppColors.darkCard
            : AppColors.accentSoft,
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
            child: Text(AppStrings.of(context, 'retry')),
          ),
        ],
      ),
    );
  }

  /// Đang tải lần đầu: vòng quay + một dòng chữ, cuộn được để kéo
  /// refresh vẫn hoạt động.
  Widget _buildFeedLoading(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        24,
        96,
        24,
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'Đang tải bảng tin...',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
      ],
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
              AppStrings.of(context, 'emptyFeed'),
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
              AppStrings.of(context, 'emptyFeedSub'),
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
      controller: _scrollController,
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
          return FeedReviewCard(
            review: item,
            onTap: item.placeId.isEmpty
                ? null
                : () => context.push('/place/${item.placeId}'),
          );
        }
        final post = item as FeedPost;
        return PostCard(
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
        );
      },
    );
  }
}
