import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'friends_tab.dart';
import 'post_card.dart';

/// Feed (tab Home).
/// Không có nút "Đăng bài" (đăng bài đi qua tab Profile),
/// không có thẻ thời tiết hay City Stories.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  int _tabIndex = 0; // 0 = Dành cho bạn, 1 = Bạn bè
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
    final posts = feedState.posts.where((p) {
      if (selectedCat == null) return true;
      return p.category == selectedCat;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            Expanded(
              // AnimatedSwitcher thay IndexedStack: chuyển tab có fade,
              // và FriendsTab chỉ được build khi tab Bạn bè đang mở.
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: _tabIndex == 0
                    ? Column(
                        key: const ValueKey('feed-for-you'),
                        children: [
                          FilterChipRow(
                            labels: _filters,
                            icons: _filterIcons,
                            selectedIndex: _filterIndex,
                            onSelected: (i) => setState(
                              () => _filterIndex = _filterIndex == i ? -1 : i,
                            ),
                            leadingIcon: Icons.send,
                            onLeadingTap: () =>
                                setState(() => _filterIndex = -1),
                          ),
                          const SizedBox(height: 16),
                          // Đang tải lại khi đã có bài: thanh loading mảnh
                          // dưới chip lọc (giữ nguyên 2px để layout không
                          // nhảy khi thanh hiện/ẩn).
                          SizedBox(
                            height: 2,
                            child: feedState.isRefreshing
                                ? const LinearProgressIndicator(minHeight: 2)
                                : null,
                          ),
                          // Tải lại lỗi khi đã có bài: banner lỗi + thử lại,
                          // bài cũ vẫn hiển thị phía dưới.
                          if (feedState.error != null &&
                              feedState.posts.isNotEmpty)
                            _buildInlineErrorBanner(context, feedState.error!),
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: () =>
                                  ref.read(feedProvider.notifier).load(),
                              child: _buildFeedBody(context, feedState, posts),
                            ),
                          ),
                        ],
                      )
                    : const FriendsTab(key: ValueKey('feed-friends')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  flex: 2,
                  child: _TopTab(
                    label: 'Dành cho bạn',
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  flex: 1,
                  child: _TopTab(
                    label: 'Bạn bè',
                    selected: _tabIndex == 1,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                ),
              ],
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
  /// Dùng `feedState.posts` (chưa lọc theo chip) để quyết định skeleton /
  /// màn lỗi: chip lọc không được làm skeleton hiện nhầm khi đã có bài
  /// nhưng lọc ra rỗng.
  Widget _buildFeedBody(
    BuildContext context,
    FeedState feedState,
    List<FeedPost> posts,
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
    return _buildFeedList(context, posts, feedState.feedEvents);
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

  /// Section "Sự kiện sắp tới": chỉ hiện khi
  /// có sự kiện; chạm 1 thẻ mở chi tiết sự kiện (`/events/:id`).
  Widget _buildEventsSection(BuildContext context, List<FeedEvent> events) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Sự kiện sắp tới',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => context.push('/events'),
              child: Text(
                'Xem tất cả',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: events.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final event = events[i];
              return GestureDetector(
                onTap: () => context.push('/events/${event.id}'),
                child: Container(
                  width: 248,
                  padding: const EdgeInsets.all(12),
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
                          const Icon(
                            Icons.celebration_outlined,
                            size: 16,
                            color: AppColors.accentPink,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              event.dateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFeedList(
    BuildContext context,
    List<FeedPost> posts,
    List<FeedEvent> feedEvents,
  ) {
    if (posts.isEmpty) {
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
          // Có sự kiện nhưng chưa có bài: vẫn hiện section sự kiện.
          if (feedEvents.isNotEmpty) ...[
            _buildEventsSection(context, feedEvents),
            const SizedBox(height: 28),
          ],
          AppImage(
            path: AppImages.travelPlan,
            width: double.infinity,
            height: 190,
            borderRadius: 16,
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Chưa có bài đăng trong mục này',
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
              'Thử đổi bộ lọc hoặc sang tab Bạn bè để xem bài mới.',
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

    // Section sự kiện (khi có) chiếm item đầu, các bài viết theo sau.
    final showEvents = feedEvents.isNotEmpty;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: posts.length + (showEvents ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 28),
      itemBuilder: (_, i) {
        if (showEvents && i == 0) {
          return _buildEventsSection(context, feedEvents);
        }
        final post = posts[i - (showEvents ? 1 : 0)];
        return FadeSlideIn(
          delay: Duration(milliseconds: (i % 5) * 60),
          child: PostCard(
            post: post,
            onTap: () => context.push('/home/post/${post.id}'),
            // Chỉ mở Ticket card khi bài thật sự gắn trip (backend
            // trả tripId); trước đây fallback id mock 'trip_hue_2026' nên
            // bấm bài không có trip cũng mở nhầm chi tiết trip Huế.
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

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected
                  ? AppColors.textPrimary(context)
                  : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected
                ? AppColors.textPrimary(context)
                : AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}
