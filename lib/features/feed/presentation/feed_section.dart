import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../../auth/application/auth_provider.dart';
import '../../explore/application/explore_provider.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';

class FeedSection extends ConsumerWidget {
  const FeedSection({super.key});

  static const _categories = [
    'Tất cả',
    'Chuyến đi',
    'Nhà hàng',
    'Đồ uống',
    'Tham quan',
    'Lưu trú',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(feedProvider);
    final explore = ref.watch(exploreProvider);
    final userName = ref.watch(authProvider).user?.displayName ?? 'Bạn';

    final filteredPosts = feed.posts.where((p) {
      if (feed.selectedCategory == 'Tất cả') return true;
      return p.category == feed.selectedCategory;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tab Dành cho bạn / Bạn bè (mục 14.1 & 14.3)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _FeedTabChip(
                label: 'Dành cho bạn',
                selected: feed.selectedTab == 0,
                onTap: () => ref.read(feedProvider.notifier).selectTab(0),
              ),
              const SizedBox(width: 8),
              _FeedTabChip(
                label: 'Bạn bè',
                selected: feed.selectedTab == 1,
                onTap: () => ref.read(feedProvider.notifier).selectTab(1),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _openCreatePostSheet(context, ref, userName),
                icon: const Icon(LucideIcons.square_pen, size: 16),
                label: const Text('Đăng bài'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Chip lọc danh mục
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final cat = _categories[i];
              final selected = feed.selectedCategory == cat;
              return ChoiceChip(
                label: Text(cat),
                selected: selected,
                selectedColor: AppColors.accentPink.withValues(alpha: 0.16),
                labelStyle: TextStyle(
                  color: selected ? AppColors.accentPink : null,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12,
                ),
                onSelected: (_) =>
                    ref.read(feedProvider.notifier).selectCategory(cat),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        // Thẻ thời tiết (mục 4.3)
        if (explore.weather != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.cloud_sun,
                      color: AppColors.primary,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${explore.weather!.city} · ${explore.weather!.tempC}°C',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${explore.weather!.condition} · Cảm giác như ${explore.weather!.feelsLikeC}°C · ${explore.weather!.aqiLabel}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (feed.selectedTab == 1) ...[
          // Tab Bạn bè: Top tích cực tuần này + Empty state (mục 14.3)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text(
              'Top tích cực tuần này',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          const SizedBox(height: 8),
          ...feed.topActive.map(
            (u) => ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                child: Text(
                  '#${u.rank}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              title: Text(
                u.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${u.checkinCount} check-in'),
              trailing: OutlinedButton(
                onPressed: () =>
                    ref.read(feedProvider.notifier).toggleFollowTopUser(u.id),
                child: Text(u.isFollowing ? 'Đang theo dõi' : '+ Theo dõi'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              child: Column(
                children: [
                  PengooMascot(size: 76),
                  SizedBox(height: 12),
                  Text(
                    'Bạn bè chưa có bài nào',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Những bạn bè theo dõi chưa chia sẻ check-in hay lịch trình công khai. Theo dõi thêm người để tab này có nội dung.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          // City stories
          if (explore.stories.isNotEmpty) ...[
            SizedBox(
              height: 84,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: explore.stories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final st = explore.stories[i];
                  return Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: st.viewed
                                ? AppColors.textMuted
                                : AppColors.accentPink,
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 24,
                          backgroundColor: st.color.withValues(alpha: 0.2),
                          child: Text(
                            st.city.characters.first,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: st.color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        st.city,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
          // Feed cards
          ...filteredPosts.map(
            (post) => _FeedPostCard(
              post: post,
              onLike: () => ref.read(feedProvider.notifier).toggleLike(post.id),
              onSave: () {
                ref.read(feedProvider.notifier).toggleSave(post.id);
                showTopAppToast(
                  context,
                  post.isSaved ? 'Đã bỏ lưu bài' : 'Đã lưu bài viết',
                );
              },
              onComment: () => _openCommentsSheet(context, ref, post, userName),
              onHide: () => ref.read(feedProvider.notifier).hidePost(post.id),
            ),
          ),
        ],
      ],
    );
  }

  void _openCommentsSheet(
    BuildContext context,
    WidgetRef ref,
    FeedPost post,
    String userName,
  ) {
    final ctrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final latest = sheetRef
              .watch(feedProvider)
              .posts
              .firstWhere((p) => p.id == post.id, orElse: () => post);
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bình luận (${latest.comments.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                if (latest.comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Chưa có bình luận nào. Hãy là người đầu tiên!',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                else
                  ...latest.comments.map(
                    (c) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 16,
                        child: Text(c.authorName.characters.first),
                      ),
                      title: Text(
                        c.authorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(c.content),
                      trailing: Text(
                        c.createdAtLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(
                          hintText: 'Viết bình luận...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () {
                        sheetRef
                            .read(feedProvider.notifier)
                            .addComment(post.id, userName, ctrl.text);
                        ctrl.clear();
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      icon: const Icon(LucideIcons.send, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openCreatePostSheet(
    BuildContext context,
    WidgetRef ref,
    String userName,
  ) {
    final placeCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    var category = 'Đồ uống';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Đăng bài mới (Mock)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: placeCtrl,
                decoration: const InputDecoration(labelText: 'Tên địa điểm *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressCtrl,
                decoration: const InputDecoration(labelText: 'Địa chỉ'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                items: const [
                  DropdownMenuItem(value: 'Đồ uống', child: Text('Đồ uống')),
                  DropdownMenuItem(value: 'Nhà hàng', child: Text('Nhà hàng')),
                  DropdownMenuItem(value: 'Tham quan', child: Text('Tham quan')),
                  DropdownMenuItem(value: 'Chuyến đi', child: Text('Chuyến đi')),
                ],
                onChanged: (v) => setSheetState(() => category = v ?? 'Đồ uống'),
                decoration: const InputDecoration(labelText: 'Danh mục'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: captionCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Cảm nhận của bạn'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (placeCtrl.text.trim().isEmpty) return;
                  ref.read(feedProvider.notifier).createPost(
                    authorName: userName,
                    placeName: placeCtrl.text.trim(),
                    address: addressCtrl.text.trim().isEmpty
                        ? 'Việt Nam'
                        : addressCtrl.text.trim(),
                    category: category,
                    caption: captionCtrl.text.trim().isEmpty
                        ? 'Trải nghiệm tuyệt vời!'
                        : captionCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                  showTopAppToast(context, 'Đã đăng bài');
                },
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text('Đăng bài'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedTabChip extends StatelessWidget {
  const _FeedTabChip({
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.darkBackground : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.darkBackground : AppColors.lightBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textMuted,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _FeedPostCard extends StatelessWidget {
  const _FeedPostCard({
    required this.post,
    required this.onLike,
    required this.onSave,
    required this.onComment,
    required this.onHide,
  });

  final FeedPost post;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback onComment;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: post.accentColor.withValues(alpha: 0.16),
                    child: Text(
                      post.authorName.characters.first.toUpperCase(),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: post.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.isTripShare
                              ? '${post.authorName} đã chia sẻ chuyến đi'
                              : post.authorName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${post.createdAtLabel} · ${post.address}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'hide') onHide();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'hide', child: Text('Ẩn bài viết')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                post.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              if (post.isTripShare)
                Text(
                  'NGÀY ${post.tripDays} · ĐIỂM ĐẾN ${post.tripStops} · NGƯỜI ĐI ${post.tripMembers}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                )
              else
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFF59E0B),
                      size: 16,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        '${post.rating} (${post.reviewCount}) · Đồ ăn ${post.foodScore} · Giá cả ${post.priceScore} · Không gian ${post.spaceScore} · Dịch vụ ${post.serviceScore}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(post.caption, style: const TextStyle(height: 1.4)),
              const SizedBox(height: 10),
              // Ảnh minh họa gradient đại diện bài đăng
              Container(
                height: 130,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    colors: [
                      post.accentColor.withValues(alpha: 0.85),
                      post.accentColor.withValues(alpha: 0.45),
                    ],
                  ),
                ),
                child: Center(
                  child: Icon(
                    post.isTripShare ? LucideIcons.route : LucideIcons.image,
                    color: Colors.white70,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: onLike,
                    icon: Icon(
                      post.isLiked ? Icons.favorite : Icons.favorite_border,
                      color: post.isLiked ? AppColors.accentPink : null,
                      size: 20,
                    ),
                  ),
                  Text('${post.likeCount}'),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: onComment,
                    icon: const Icon(LucideIcons.message_circle, size: 19),
                  ),
                  Text('${post.comments.length}'),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () =>
                        showTopAppToast(context, 'Đã sao chép liên kết bài đăng'),
                    icon: const Icon(LucideIcons.share_2, size: 18),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: onSave,
                    icon: Icon(
                      post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                      color: post.isSaved ? AppColors.primary : null,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
