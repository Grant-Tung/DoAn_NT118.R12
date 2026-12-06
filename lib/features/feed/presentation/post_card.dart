import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../data/feed_models.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onTripTap,
    this.onLike,
    this.onComment,
    this.onBookmark,
    this.onHide,
  });

  final FeedPost post;
  final VoidCallback? onTap;
  final VoidCallback? onTripTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onBookmark;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final subRatings = <(String, int)>[
      if (post.foodScore > 0) ('Đồ ăn', post.foodScore),
      if (post.priceScore > 0) ('Giá cả', post.priceScore),
      if (post.spaceScore > 0) ('Không gian', post.spaceScore),
      if (post.serviceScore > 0) ('Dịch vụ', post.serviceScore),
    ];

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(
                imagePath: post.authorAvatar,
                name: post.authorName,
                color: post.accentColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.authorName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      post.createdAtLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onTap,
                icon: const Icon(Icons.info_outline, color: AppColors.muted),
                visualDensity: VisualDensity.compact,
              ),
              if (onHide != null)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz, color: AppColors.muted),
                  onSelected: (v) {
                    if (v == 'hide') onHide?.call();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'hide', child: Text('Ẩn bài viết')),
                  ],
                )
              else
                const Icon(Icons.more_horiz, color: AppColors.muted),
            ],
          ),
          const SizedBox(height: 8),
          if (post.isTripShare)
            SharedTripCard(post: post, onTap: onTripTap)
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on,
                  size: 16,
                  color: AppColors.accentPink,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              post.placeName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ),
                          if (post.rating > 0) ...[
                            const SizedBox(width: 6),
                            RatingText(
                              rating: post.rating,
                              count: post.reviewCount > 0
                                  ? formatDotCount(post.reviewCount)
                                  : null,
                              size: 13,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        post.address,
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (post.caption.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                post.caption,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textBody(context),
                ),
              ),
            ],
            if (subRatings.isNotEmpty) ...[
              const SizedBox(height: 6),
              SubRatingRow(ratings: subRatings),
            ],
          ],
          const SizedBox(height: 10),
          _PostImages(post: post),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: onLike,
                child: Row(
                  children: [
                    Icon(
                      post.isLiked ? Icons.favorite : Icons.favorite_border,
                      size: 22,
                      color: post.isLiked
                          ? AppColors.accentPink
                          : AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.likeCount}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              GestureDetector(
                onTap: onComment ?? onTap,
                child: Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 21,
                      color: AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.comments.length}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Icon(
                Icons.send_outlined,
                size: 21,
                color: AppColors.textSecondary(context),
              ),
              const Spacer(),
              IconButton(
                onPressed: onBookmark,
                icon: Icon(
                  post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  size: 22,
                  color: post.isSaved
                      ? AppColors.primary
                      : AppColors.textSecondary(context),
                ),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostImages extends StatelessWidget {
  const _PostImages({required this.post});

  final FeedPost post;

  /// Chạm ảnh -> mở trình xem ảnh toàn màn hình (lướt + zoom + chia sẻ),
  /// thay vì mở chi tiết bài đăng như chạm vào phần còn lại của card.
  void _openViewer(BuildContext context, List<String> images, int index) {
    openPhotoViewer(
      context,
      PhotoViewerArgs(
        images: images,
        initialIndex: index,
        title: post.authorName,
        subtitle: post.createdAtLabel,
        placeName: post.placeName,
        placeAddress: post.address,
        placeRating: post.rating > 0 ? post.rating : null,
        placeReviewCount: post.reviewCount > 0 ? post.reviewCount : null,
        placeThumb: images.first,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Bài chia sẻ chuyến đi đã có ảnh thumb trong SharedTripCard: bỏ ảnh
    // đầu tiên ở đây để không hiển thị trùng 2 lần trong cùng một bài.
    final images = post.isTripShare
        ? post.images.skip(1).toList()
        : post.images;
    if (images.isEmpty) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              post.accentColor.withValues(alpha: 0.85),
              post.accentColor.withValues(alpha: 0.45),
            ],
          ),
        ),
        child: Icon(
          post.isTripShare ? Icons.route : Icons.image_outlined,
          color: Colors.white70,
          size: 42,
        ),
      );
    }
    if (images.length == 1) {
      return GestureDetector(
        onTap: () => _openViewer(context, images, 0),
        child: AppImage(
          path: images.first,
          width: double.infinity,
          height: 260,
          borderRadius: 16,
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => _openViewer(context, images, 0),
            child: AppImage(
              path: images[0],
              height: 210,
              borderRadius: 12,
              // D1: ảnh nằm trong Expanded nên AppImage không tự suy ra
              // được chiều rộng hiển thị — truyền tường minh nửa màn
              // hình (trừ padding 16×2 + khoảng giữa 6) × DPR.
              memCacheWidth: _halfFeedImageWidth(context),
              memCacheHeight:
                  (210 * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: GestureDetector(
            onTap: () => _openViewer(context, images, 1),
            child: AppImage(
              path: images[1],
              height: 210,
              borderRadius: 12,
              memCacheWidth: _halfFeedImageWidth(context),
              memCacheHeight:
                  (210 * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
          ),
        ),
      ],
    );
  }

  /// Chiều rộng hiển thị (pixel vật lý) của 1 ảnh trong hàng 2 ảnh của
  /// bài feed: (rộng màn hình − padding 16×2 − khoảng giữa 6) / 2 × DPR.
  static int _halfFeedImageWidth(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    return ((screenWidth - 32 - 6) / 2 * dpr).round();
  }
}

class SharedTripCard extends StatelessWidget {
  const SharedTripCard({super.key, required this.post, this.onTap});

  final FeedPost post;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final thumb = post.images.isNotEmpty
        ? post.images.first
        : AppImages.hueTemple;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 14,
                        color: AppColors.accentPink,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        post.placeName,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Stat(label: 'NGÀY', value: '${post.tripDays ?? 3}'),
                      const SizedBox(width: 22),
                      _Stat(
                        label: 'ĐIỂM DỪNG',
                        value: '${post.tripStops ?? 27}',
                      ),
                      const SizedBox(width: 22),
                      _Stat(
                        label: 'NGƯỜI ĐI',
                        value: '${post.tripMembers ?? 1}',
                      ),
                    ],
                  ),
                  if (post.caption.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      post.caption,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textBody(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            AppImage(path: thumb, width: 84, height: 84, borderRadius: 12),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: AppColors.textSecondary(context),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
      ],
    );
  }
}
