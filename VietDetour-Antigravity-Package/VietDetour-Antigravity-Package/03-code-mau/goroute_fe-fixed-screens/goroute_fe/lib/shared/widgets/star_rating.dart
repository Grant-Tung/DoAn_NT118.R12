import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// "★ 4.7 (12.641)" — amber star + rating + review count in ().
class RatingText extends StatelessWidget {
  const RatingText({super.key, required this.rating, this.count, this.size = 14});
  final double rating;
  final String? count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star, color: AppColors.starAmber, size: size + 2),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: TextStyle(fontSize: size, color: AppColors.grey),
          ),
        ],
      ],
    );
  }
}

/// "Đồ ăn ★5" — label + amber star + value (used under place names in posts).
class SubRatingRow extends StatelessWidget {
  const SubRatingRow({super.key, required this.ratings});
  final List<(String, int)> ratings;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      children: ratings
          .map(
            (r) => RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.body,
                  fontFamily: 'BeVietnamPro',
                ),
                children: [
                  TextSpan(text: '${r.$1} '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(Icons.star, color: AppColors.starAmber, size: 13),
                  ),
                  TextSpan(
                    text: '${r.$2}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
