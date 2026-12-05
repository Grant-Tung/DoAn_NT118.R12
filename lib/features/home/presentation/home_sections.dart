import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../explore/data/explore_models.dart';
import '../../trip_detail/data/trip_models.dart';

/// Các section của Home (§4.1) — trước đây nằm rải trong MapScreen/Feed,
/// nay tách thành module `home/` riêng. Route và hành vi giữ nguyên:
/// MapScreen vẫn là màn `/map`, chỉ import các widget này.

/// Thẻ chuyến đi sắp tới / đang diễn ra + nhắc trip.
class HomeUpcomingTripCard extends StatelessWidget {
  const HomeUpcomingTripCard({super.key, required this.trip});

  final Trip trip;

  String _reminder(DateTime now) {
    final start = trip.startDate;
    final end = trip.endDate;
    if (start == null || end == null) return trip.dateRangeLabel;
    final today = DateTime(now.year, now.month, now.day);
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    if (!startDay.isAfter(today) && !endDay.isBefore(today)) {
      final left = endDay.difference(today).inDays;
      return 'Đang diễn ra · còn $left ngày';
    }
    final days = startDay.difference(today).inDays;
    if (days == 0) return 'Khởi hành hôm nay';
    if (days == 1) return 'Khởi hành ngày mai';
    return 'Khởi hành sau $days ngày';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/trips/${trip.id}'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.luggage_outlined,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trip.dateRangeLabel} · ${_reminder(DateTime.now())}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

/// Hoạt động tiếp theo trong ngày của chuyến đang diễn ra.
class HomeNextActivityCard extends StatelessWidget {
  const HomeNextActivityCard({
    super.key,
    required this.activity,
    required this.tripTitle,
  });

  final TripActivity activity;
  final String tripTitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Text(
              activity.time,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tiếp theo hôm nay',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  activity.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '$tripTitle · ${activity.category}',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tour & hoạt động công khai gần bạn (dạng dải ngang).
class HomeNearbyToursSection extends StatelessWidget {
  const HomeNearbyToursSection({super.key, required this.places});

  final List<PlaceSummary> places;

  @override
  Widget build(BuildContext context) {
    if (places.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Tour & hoạt động gần bạn',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => context.push('/map/explore'),
              child: Text(
                'Xem tất cả',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 176,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: places.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final p = places[i];
              return GestureDetector(
                onTap: () => context.push('/place/${p.id}'),
                child: SizedBox(
                  width: 162,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => openPhotoViewer(
                          context,
                          PhotoViewerArgs(
                            images: [p.image],
                            placeName: p.name,
                            placeAddress: p.address,
                            placeRating: p.rating,
                            placeReviewCount: p.reviewCount,
                            placeThumb: p.image,
                            placeId: p.id,
                          ),
                        ),
                        child: AppImage(
                          path: p.image,
                          width: 162,
                          height: 112,
                          borderRadius: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${p.city} · ${p.rating} ★ · ${p.itineraryCount} lịch trình',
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
              );
            },
          ),
        ),
      ],
    );
  }
}
