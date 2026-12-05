import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';
import 'friends_tab.dart';
import 'post_card.dart';

/// Feed (tab Home) — Hình 14.1 / 14.3 / 14.8.
/// Không có nút "Đăng bài" (đăng bài đi qua tab Profile),
/// không có thẻ thời tiết hay City Stories.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  int _tabIndex = 0; // 0 = Dành cho bạn, 1 = Bạn bè
  int _filterIndex = -1; // -1 = không chip nào được chọn mặc định (Hình 14.1)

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
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: () =>
                                  ref.read(feedProvider.notifier).load(),
                              child: _buildFeedList(context, posts),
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
                _TopTab(
                  label: 'Dành cho bạn',
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                const SizedBox(width: 20),
                _TopTab(
                  label: 'Bạn bè',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
              ],
            ),
          ),
          CircleIconButton(
            icon: Icons.search,
            onTap: () => context.go('/map'),
          ),
          const SizedBox(width: 10),
          CircleIconButton(
            icon: Icons.notifications_outlined,
            onTap: () => context.push('/notifications'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedList(BuildContext context, List<FeedPost> posts) {
    if (posts.isEmpty) {
      // Luôn cuộn được để kéo-refresh hoạt động cả khi danh sách rỗng.
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 48, 16, 110),
        children: [
          Center(
            child: Text(
              'Chưa có bài đăng trong mục này',
              style: TextStyle(color: AppColors.textSecondary(context)),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
      itemCount: posts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 28),
      itemBuilder: (_, i) {
        final post = posts[i];
        return PostCard(
          post: post,
          onTap: () => context.push('/home/post/${post.id}'),
          onTripTap: () =>
              context.push('/shared-trip/${post.tripId ?? 'trip_hue_2026'}'),
          onLike: () => ref.read(feedProvider.notifier).toggleLike(post.id),
          onComment: () => context.push('/home/post/${post.id}'),
          onHide: () => ref.read(feedProvider.notifier).hidePost(post.id),
          onBookmark: () {
            ref.read(feedProvider.notifier).toggleSave(post.id);
            showTopAppToast(
              context,
              post.isSaved ? 'Đã bỏ lưu' : 'Đã thêm',
            );
          },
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
          style: TextStyle(
            fontSize: 18,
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
