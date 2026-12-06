import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../application/public_profile_provider.dart';

/// Hồ sơ công khai của người khác — đích của deep link
/// `https://onestudy.id.vn/goroute/u/{id}` và `ondetour://user/{id}` (P2-11).
/// Chỉ hiển thị thông tin công khai; không có nút theo dõi ở đây (luồng
/// theo dõi nằm ở màn Tìm kiếm).
class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(publicUserProvider(userId));
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.of(context, 'navProfile'))),
      body: user.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppStrings.of(context, 'profileLoadError')),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.refresh(publicUserProvider(userId)),
                  child: Text(AppStrings.of(context, 'retry')),
                ),
              ],
            ),
          ),
        ),
        data: (profile) {
          final name = profile.displayName.isNotEmpty
              ? profile.displayName
              : profile.username;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                AppAvatar(
                  name: name,
                  imagePath: profile.avatarUrl.isEmpty
                      ? null
                      : profile.avatarUrl,
                  radius: 44,
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                if (profile.username.isNotEmpty)
                  Text(
                    '@${profile.username}',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    profile.bio,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _Stat(label: AppStrings.of(context, 'trips'), value: profile.tripCount),
                    _Stat(label: AppStrings.of(context, 'checkIn'), value: profile.checkinCount),
                    _Stat(label: AppStrings.of(context, 'reviews'), value: profile.reviewCount),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }
}
