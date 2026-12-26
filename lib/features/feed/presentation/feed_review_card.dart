import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../explore/data/mock_catalog.dart';
import '../../explore/data/review_repository.dart';

/// Thẻ đánh giá/nhận xét địa điểm trong Feed chính.
///
/// Feed chỉ trộn hai loại nội dung là bài đăng và thẻ này. Chạm vào thẻ
/// mở chi tiết địa điểm tương ứng.
class FeedReviewCard extends StatelessWidget {
  const FeedReviewCard({super.key, required this.review, this.onTap});

  final PlaceReview review;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final place = MockCatalog.placeById(review.placeId);
    final placeName = review.placeName.isNotEmpty
        ? review.placeName
        : (place?.originalName ?? place?.name ?? 'Địa điểm');
    final placeImage = place?.image.isNotEmpty == true
        ? place!.image
        : (review.photoUrls.isNotEmpty ? review.photoUrls.first : '');
    final placeMeta = [
      if (place?.city.isNotEmpty == true) place!.city,
      if (place?.address.isNotEmpty == true) place!.address,
    ].join(' · ');
    final timeLabel = review.timeLabel.isEmpty ? 'Gần đây' : review.timeLabel;

    return Semantics(
      button: true,
      label: 'Đánh giá của ${review.authorName} về $placeName',
      child: Material(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        child: InkWell(
          key: ValueKey('feed_review_${review.id}'),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
              border: Border.all(color: AppColors.border(context)),
              boxShadow: AppColors.isDark(context)
                  ? null
                  : AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppAvatar(
                      imagePath: review.avatarPath,
                      name: review.authorName,
                      radius: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            review.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Text(
                            timeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoftBg(context),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Đánh giá',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.isDark(context)
                              ? AppColors.darkTextPrimary
                              : AppColors.primaryFilled,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Icon(
                        i < review.overallScore
                            ? Icons.star
                            : Icons.star_border,
                        size: 18,
                        color: AppColors.starAmber,
                      ),
                    const SizedBox(width: 6),
                    Text(
                      '${review.overallScore}/5',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                if (review.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    review.text.trim(),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppColors.textBody(context),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (placeImage.isNotEmpty) ...[
                      AppImage(
                        path: placeImage,
                        width: 64,
                        height: 64,
                        borderRadius: AppColors.imageRadius,
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                size: 16,
                                color: AppColors.accentPink,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  placeName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (placeMeta.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              placeMeta,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
