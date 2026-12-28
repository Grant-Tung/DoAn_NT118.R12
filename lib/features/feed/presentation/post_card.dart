import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/profile_slug.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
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
    final authorSlug = profileSlug(
      handle: post.authorHandle,
      name: post.authorName,
    );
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
              // Bấm avatar/tên tác giả mở hồ sơ công khai. Detector
              // trong cùng này thắng gesture arena nên chạm vào đây
              // không kích hoạt onTap mở bài của thẻ ngoài (cùng cơ
              // chế với nút tim/bình luận/ảnh lồng bên trong thẻ).
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Xem hồ sơ của ${post.authorName}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    // Không suy ra được slug thì để null: chạm vào
                    // header rơi xuống onTap mở bài của thẻ ngoài.
                    onTap: authorSlug == null
                        ? null
                        : () {
                            if (GoRouter.maybeOf(context) == null) return;
                            context.push('/users/$authorSlug');
                          },
                    child: Row(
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
                      ],
                    ),
                  ),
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
            if (post.placeName.isNotEmpty)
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
                        if (post.address.isNotEmpty)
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
            if (post.feeling.isNotEmpty ||
                post.attachedTripTitle.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (post.feeling.isNotEmpty)
                    _PostMetaChip(
                      icon: Icons.emoji_emotions_outlined,
                      label: post.feeling,
                    ),
                  if (post.attachedTripTitle.isNotEmpty)
                    _PostMetaChip(
                      icon: Icons.route_outlined,
                      label: post.attachedTripTitle,
                    ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 10),
          _PostImages(post: post),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: onLike == null
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        onLike!();
                      },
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
                onTap: (onComment ?? onTap) == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        (onComment ?? onTap)!();
                      },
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
                onPressed: onBookmark == null
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        onBookmark!();
                      },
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
      // Bài chia sẻ trip: ảnh cover đã là hero lớn trong SharedTripCard
      // không hiện thêm gì ở đây. Trước đây là hộp gradient xanh cao
      // 200px trống với 1 icon, nhìn như lỗi (đặc biệt khi bài chỉ có
      // đúng 1 ảnh là cover thì skip(1) cũng rỗng).
      if (post.isTripShare) return const SizedBox.shrink();
      // Bài thường thật sự không có ảnh: dải nhỏ gọn có chủ đích (icon +
      // tên địa điểm) thay cho hộp gradient to trống trước đây.
      return Container(
        height: 56,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.isDark(context)
              ? AppColors.darkCard
              : AppColors.screenBlue,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.image_outlined, size: 20, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                post.placeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Chưa có ảnh',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      );
    }
    // Khung ảnh 4:3: một ảnh chiếm trọn khung, nhiều ảnh
    // vuốt ngang trong cùng khung, có chấm chỉ báo + bộ đếm góc phải.
    return _PostImagePager(
      images: images,
      onImageTap: (index) => _openViewer(context, images, index),
    );
  }
}

/// Chip nhỏ hiện cảm xúc / chuyến đi gắn kèm bài đăng.
class _PostMetaChip extends StatelessWidget {
  const _PostMetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.isDark(context)
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryFilled),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ảnh bài đăng trong khung 4:3, vuốt ngang khi có nhiều ảnh.
class _PostImagePager extends StatefulWidget {
  const _PostImagePager({required this.images, required this.onImageTap});

  final List<String> images;
  final ValueChanged<int> onImageTap;

  @override
  State<_PostImagePager> createState() => _PostImagePagerState();
}

class _PostImagePagerState extends State<_PostImagePager> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(
            children: [
              PageView.builder(
                itemCount: images.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => widget.onImageTap(i),
                  child: AppImage(
                    path: images[i],
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    borderRadius: 16,
                  ),
                ),
              ),
              if (images.length > 1)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_page + 1}/${images.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < images.length; i++)
                Container(
                  width: i == _page ? 16 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: i == _page
                        ? AppColors.primaryFilled
                        : AppColors.muted.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class SharedTripCard extends ConsumerWidget {
  const SharedTripCard({super.key, required this.post, this.onTap});

  final FeedPost post;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Tổng chi lấy động từ chuyến công khai theo tripId của bài, không
    // hardcode theo từng chuyến. Đang tải/lỗi/không có chuyến/tổng chi
    // bằng 0 thì ẩn stat TỔNG CHI thay vì hiện số sai.
    final tripId = post.tripId;
    final totalLabel = (tripId == null || tripId.isEmpty)
        ? null
        : ref
              .watch(publicTripProvider(tripId))
              .when(
                data: (trip) => (trip != null && trip.totalExpenseVnd > 0)
                    ? formatVndTrieu(trip.totalExpenseVnd)
                    : null,
                loading: () => null,
                error: (_, _) => null,
              );
    // Ảnh hero = ảnh cover thật của trip (ảnh đầu của bài). Chưa có ảnh
    // thì dùng ảnh Thiên Mụ (điểm dừng ngày 1 của trip Huế, đã là
    // fallback cũ của card): nhận ra Huế ngay, không dùng ảnh
    // resort/pool vì không mang đặc trưng Huế.
    final thumb = post.images.isNotEmpty
        ? post.images.first
        : AppImages.hueTemple;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ảnh hero lớn (thay thumb 84×84 cũ bên phải): toàn bộ chiều
            // rộng card, bo góc trên theo card; nội dung (tiêu đề /
            // địa điểm / 3 stat / caption) nằm phía dưới ảnh.
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppColors.cardRadius),
              ),
              child: AppImage(path: thumb, width: double.infinity, height: 190),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: TextStyle(
                      fontSize: 18,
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
                      Expanded(
                        child: Text(
                          post.placeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Mỗi stat một ô Expanded + FittedBox: màn hẹp
                  // 320px không tràn hàng ngang.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _Stat(
                          label: 'NGÀY',
                          value: '${post.tripDays ?? 3}',
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          label: 'ĐIỂM DỪNG',
                          value: '${post.tripStops ?? 27}',
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          label: 'NGƯỜI ĐI',
                          value: '${post.tripMembers ?? 1}',
                        ),
                      ),
                      if (totalLabel != null)
                        Expanded(
                          child: _Stat(
                            label: 'TỔNG CHI',
                            value: totalLabel,
                            valueFontSize: 15,
                          ),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryFilled,
                            side: const BorderSide(
                              color: AppColors.primaryFilled,
                            ),
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.route, size: 17),
                          label: const Text(
                            'Xem lịch trình',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (tripId != null && tripId.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              try {
                                final cloned = await ref
                                    .read(tripListProvider.notifier)
                                    .cloneTrip(tripId);
                                if (!context.mounted) return;
                                showTopAppToast(
                                  context,
                                  'Đã tạo "${cloned.title}" trong Chuyến '
                                  'của tôi. Mở tab Chuyến đi để xem.',
                                );
                              } catch (_) {
                                if (!context.mounted) return;
                                showTopAppToast(
                                  context,
                                  'Chưa tạo được lịch trình, thử lại sau',
                                );
                              }
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryFilled,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.playlist_add_check,
                              size: 17,
                            ),
                            // Nhãn dài: co chữ vừa nút ở màn 320 thay
                            // vì tràn/cắt chữ.
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Dùng lịch trình này',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.valueFontSize = 16,
  });

  final String label;
  final String value;
  final double valueFontSize;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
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
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: valueFontSize,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
