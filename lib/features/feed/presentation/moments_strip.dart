import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../application/feed_provider.dart';
import '../application/moments_provider.dart';
import '../data/moments_models.dart';

/// Dải "Khoảnh khắc bạn bè" ở đầu tab Bạn bè trong Feed (P1-12).
/// Ảnh ngang + tên người đăng; chạm vào mở bài đăng (post) hoặc địa
/// điểm (check-in). Ẩn hẳn khi chưa theo dõi ai / chưa có moments.
class MomentsStrip extends ConsumerWidget {
  const MomentsStrip({super.key});

  static String _resolvePhoto(String url) {
    if (url.startsWith('/') && EnvConfig.apiBaseUrl.isNotEmpty) {
      return '${EnvConfig.apiBaseUrl}$url';
    }
    return url;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(momentsProvider);
    if (state.isLoading && state.moments.isEmpty) {
      return const SizedBox.shrink();
    }
    if (state.error != null && state.moments.isEmpty) {
      return const SizedBox.shrink();
    }
    if (state.moments.isEmpty) return const SizedBox.shrink();

    final topActive = ref.watch(feedProvider).topActive;
    String displayName(String userId) {
      final hit = topActive.where((u) => u.id == userId).firstOrNull;
      return hit?.name ?? userId;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Khoảnh khắc bạn bè',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: state.moments.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _MomentCard(
              moment: state.moments[i],
              authorName: displayName(state.moments[i].userId),
            ),
          ),
        ),
      ],
    );
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.moment, required this.authorName});

  final Moment moment;
  final String authorName;

  @override
  Widget build(BuildContext context) {
    final photo = moment.photoUrls.isNotEmpty
        ? MomentsStrip._resolvePhoto(moment.photoUrls.first)
        : AppImages.placeholderLake;
    return GestureDetector(
      onTap: () {
        if (moment.isCheckin && moment.placeId != null) {
          context.push('/place/${moment.placeId}');
        } else {
          context.push('/home/post/${moment.id}');
        }
      },
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AppImage(path: photo, borderRadius: 16, height: 110),
                if (moment.isCheckin)
                  const Positioned(
                    top: 8,
                    left: 8,
                    child: _MomentBadge('Check-in'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                AppAvatar(name: authorName, radius: 11),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              moment.displayText,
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
  }
}

class _MomentBadge extends StatelessWidget {
  const _MomentBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
