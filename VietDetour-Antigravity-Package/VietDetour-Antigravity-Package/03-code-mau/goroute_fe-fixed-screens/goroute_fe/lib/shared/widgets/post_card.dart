import 'package:flutter/material.dart';
import '../../core/mock/mock_models.dart';
import '../../core/theme/app_colors.dart';
import 'star_rating.dart';

/// Avatar placeholder: colored circle with the author's initial.
class AuthorAvatar extends StatelessWidget {
  const AuthorAvatar({super.key, required this.name, required this.color, this.size = 44});
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}

/// Feed post card as in phone_01 / 02 / 03 / 07:
/// author row, place name + rating + address, sub-ratings,
/// photo(s) (1 large or 2-grid), like/comment/share/bookmark row.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, this.onTap, this.onTripTap, this.onBookmark});
  final FeedPost post;
  final VoidCallback? onTap;
  final VoidCallback? onTripTap;
  final VoidCallback? onBookmark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author row
          Row(
            children: [
              AuthorAvatar(name: post.author, color: post.authorAvatarColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.author,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      post.time,
                      style: const TextStyle(fontSize: 12, color: AppColors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.info_outline, color: AppColors.muted),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.more_horiz, color: AppColors.muted),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (post.sharedTrip != null)
            SharedTripCard(trip: post.sharedTrip!, onTap: onTripTap)
          else ...[
            // Place line
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on, size: 16, color: AppColors.accent),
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
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (post.placeRating != null) ...[
                            const SizedBox(width: 6),
                            RatingText(
                              rating: post.placeRating!,
                              count: post.placeReviewCount,
                              size: 13,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        post.address,
                        style: const TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (post.reviewText != null) ...[
              const SizedBox(height: 6),
              Text(
                post.reviewText!,
                style: const TextStyle(fontSize: 14, color: AppColors.body),
              ),
            ],
            if (post.subRatings.isNotEmpty) ...[
              const SizedBox(height: 6),
              SubRatingRow(
                ratings: post.subRatings.map((s) => (s.label, s.value)).toList(),
              ),
            ],
          ],
          const SizedBox(height: 10),
          // Photos
          if (post.images.length == 1)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                post.images.first,
                width: double.infinity,
                height: 280,
                fit: BoxFit.cover,
              ),
            )
          else if (post.images.length >= 2)
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      post.images[0],
                      height: 220,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      post.images[1],
                      height: 220,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          // Action row
          Row(
            children: [
              _Action(icon: Icons.favorite_border, count: post.likes),
              const SizedBox(width: 18),
              _Action(icon: Icons.chat_bubble_outline, count: post.comments),
              const SizedBox(width: 18),
              const Icon(Icons.send_outlined, size: 22, color: AppColors.grey),
              const Spacer(),
              IconButton(
                onPressed: onBookmark,
                icon: const Icon(Icons.bookmark_border, size: 22, color: AppColors.grey),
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

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.count});
  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.grey),
        const SizedBox(width: 4),
        Text('$count', style: const TextStyle(fontSize: 13, color: AppColors.grey)),
      ],
    );
  }
}

/// Shared-trip ticket card as in phone_03:
/// white rounded card, title + pin city, stats NGÀY / ĐIỂM / NGƯỜI, description.
class SharedTripCard extends StatelessWidget {
  const SharedTripCard({super.key, required this.trip, this.onTap});
  final SharedTrip trip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 14, color: AppColors.accent),
                      const SizedBox(width: 2),
                      Text(trip.city, style: const TextStyle(fontSize: 13, color: AppColors.grey)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Stat(label: 'NGÀY', value: '${trip.days}'),
                      const SizedBox(width: 22),
                      _Stat(label: 'ĐIỂM DỪNG', value: '${trip.stops}'),
                      const SizedBox(width: 22),
                      _Stat(label: 'NGƯỜI ĐI', value: '${trip.people}'),
                    ],
                  ),
                  if (trip.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      trip.description,
                      style: const TextStyle(fontSize: 13, color: AppColors.body),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(trip.image, width: 84, height: 84, fit: BoxFit.cover),
            ),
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
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: AppColors.grey,
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
        ),
      ],
    );
  }
}
