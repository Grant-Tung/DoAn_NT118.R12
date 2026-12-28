import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_images.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/data/feed_models.dart';
import '../application/profile_provider.dart';
import '../application/public_profile_provider.dart';
import '../data/profile_repository.dart';
import '../data/profile_sample_data.dart';
import 'profile_blogger_widgets.dart';

/// Hồ sơ công khai của người khác theo bố cục travel blogger — đích
/// của deep link `travelplanner.app/u/{id}`, route `/users/:id` và
/// thao tác bấm tác giả trên Feed/Chat (slug từ handle).
class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  bool _following = false;

  /// Nhóm đang chọn trong tab Đã lưu: 0 Địa điểm · 1 Quán ăn.
  int _savedGroup = 0;

  void _openChat(UserProfile profile) {
    final slug = normalizeProfileSlug(profile.username);
    // Matchaa đã có hội thoại sẵn trong hộp thư; còn lại về danh sách chat.
    if (slug == 'matchaa') {
      context.push('/chat/conv_friend');
    } else {
      context.go('/chat');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(publicUserProvider(widget.userId));
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: user.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.of(context, 'profileLoadError'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textPrimary(context)),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.refresh(publicUserProvider(widget.userId)),
                  child: Text(AppStrings.of(context, 'retry')),
                ),
              ],
            ),
          ),
        ),
        data: (profile) => _buildProfile(context, profile),
      ),
    );
  }

  Widget _buildProfile(BuildContext context, UserProfile profile) {
    final name = profile.displayName.isNotEmpty
        ? profile.displayName
        : profile.username;
    final slug = normalizeProfileSlug(
      profile.username.isNotEmpty ? profile.username : widget.userId,
    );
    final seed = slug.codeUnits.fold<int>(0, (a, c) => a + c);
    final provinceCount = profile.provinceCount > 0
        ? profile.provinceCount
        : 12;
    final location = profile.location.isNotEmpty
        ? profile.location
        : 'Việt Nam';
    final posts = ref.watch(feedProvider).posts;

    return BloggerProfileView(
      displayName: name,
      handle: '@${profile.username}',
      avatarPath: profile.avatarUrl.isEmpty
          ? AppImages.woman2
          : profile.avatarUrl,
      coverPath: profile.coverImage.isEmpty
          ? AppImages.hueTemple
          : profile.coverImage,
      locationLine: '$location · $provinceCount tỉnh đã đi',
      bio: profile.bio.isNotEmpty
          ? profile.bio
          : 'Chia sẻ lịch trình, quán ngon và chi phí thật cho những '
                'chuyến đi khắp Việt Nam.',
      isVerified: profile.isVerified,
      showBackButton: true,
      avatarActions: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfileActionButton(
            label: _following
                ? AppStrings.of(context, 'following')
                : AppStrings.of(context, 'follow'),
            filled: !_following,
            onTap: () => setState(() => _following = !_following),
          ),
          const SizedBox(width: 8),
          ProfileActionButton(
            label: 'Nhắn tin',
            onTap: () => _openChat(profile),
          ),
        ],
      ),
      statsBuilder: (selectTab) => ProfileStatsCard(
        stats: [
          ProfileStat(
            label: AppStrings.of(context, 'postsSection'),
            value: '${profile.postCount > 0 ? profile.postCount : 24}',
            onTap: () => selectTab(0),
          ),
          ProfileStat(
            label: AppStrings.of(context, 'trips'),
            value: '${profile.tripCount}',
            onTap: () => selectTab(1),
          ),
          ProfileStat(
            label: 'Tỉnh',
            value: '$provinceCount',
            onTap: () => context.push('/passport'),
          ),
          ProfileStat(
            label: AppStrings.of(context, 'follow'),
            value: profile.followerLabel.isNotEmpty
                ? profile.followerLabel
                : '1,2N',
          ),
        ],
      ),
      tabLabels: [
        AppStrings.of(context, 'postsSection'),
        AppStrings.of(context, 'trips'),
        'Đã lưu',
        AppStrings.of(context, 'reviews'),
      ],
      tabBodies: [
        _buildPostsTab(posts, profile, name, seed),
        _buildTripsTab(seed),
        _buildSavedTab(),
        _buildReviewsTab(seed),
      ],
      bottomPadding:
          AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
    );
  }

  /// Tab Bài viết: chỉ hiển thị khi đã kết bạn / theo dõi (_following).
  /// Chưa kết bạn thì hiện thông báo quyền riêng tư + nút kết bạn nhanh.
  Widget _buildPostsTab(
    List<FeedPost> posts,
    UserProfile profile,
    String name,
    int seed,
  ) {
    if (!_following) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline,
                size: 36,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(height: 10),
              Text(
                'Bài viết chỉ dành cho bạn bè',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Theo dõi / kết bạn với $name để xem các bài đăng cá nhân trên trang hồ sơ này.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => setState(() => _following = true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Kết bạn / Theo dõi'),
              ),
            ],
          ),
        ),
      );
    }

    final handle = '@${profile.username}'.toLowerCase();
    final authorPosts = posts
        .where(
          (p) =>
              p.authorName == profile.displayName ||
              p.authorHandle.toLowerCase() == handle,
        )
        .toList();
    final tiles = <ProfilePhotoTile>[];
    for (final post in authorPosts) {
      tiles.add(
        ProfilePhotoTile(
          images: post.images.isEmpty
              ? const [AppImages.fallbackPhoto]
              : post.images,
          title: post.title,
          subtitle: post.placeName,
          postId: post.id,
        ),
      );
    }
    for (final sample in samplePhotoTiles(offset: seed)) {
      if (tiles.length >= 12) break;
      if (tiles.isNotEmpty && tiles.last.cover == sample.cover) continue;
      tiles.add(sample);
    }
    return ProfilePhotoGrid(tiles: tiles, authorName: name);
  }

  /// Tab Chuyến đi: chuyến công khai mẫu, bấm mở chuyến thật.
  Widget _buildTripsTab(int seed) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
          for (final trip in samplePublicTrips(offset: seed))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ProfileTripCard(trip: trip),
            ),
        ],
      ),
    );
  }

  /// Tab Đã lưu: 2 nhóm Địa điểm / Quán ăn dùng chung nguồn mẫu giàu
  /// dữ liệu với Profile của mình.
  Widget _buildSavedTab() {
    final placesAsync = ref.watch(profileSavedPlacesProvider);
    final foodsAsync = ref.watch(profileSavedFoodsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ProfileGroupChip(
                label: AppStrings.of(context, 'places'),
                selected: _savedGroup == 0,
                onTap: () => setState(() => _savedGroup = 0),
              ),
              ProfileGroupChip(
                label: 'Quán ăn',
                selected: _savedGroup == 1,
                onTap: () => setState(() => _savedGroup = 1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_savedGroup == 0)
            placesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => _savedFallbackList(sampleSavedPlaces),
              data: (places) {
                if (places.isEmpty) {
                  return _savedFallbackList(sampleSavedPlaces);
                }
                return Column(
                  children: [
                    for (final place in places)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ProfileSavedTile(
                          entry: ProfileSavedEntry(
                            title: place.name,
                            subtitle: '${place.city} · ${place.category}',
                            image: place.image,
                            route: '/place/${place.id}',
                            rating: place.rating,
                          ),
                        ),
                      ),
                  ],
                );
              },
            )
          else
            foodsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => _savedFallbackList(sampleSavedFoods),
              data: (foods) {
                if (foods.isEmpty) {
                  return _savedFallbackList(sampleSavedFoods);
                }
                return Column(
                  children: [
                    for (final food in foods)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ProfileSavedTile(
                          entry: ProfileSavedEntry(
                            title: food.name,
                            subtitle: '${food.city} · ${food.placeName}',
                            image: food.image,
                            route: '/food/${food.id}',
                            rating: food.rating,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _savedFallbackList(List<ProfileSavedEntry> entries) {
    return Column(
      children: [
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ProfileSavedTile(entry: entry),
          ),
      ],
    );
  }

  /// Tab Đánh giá: review mẫu đã viết của tác giả.
  Widget _buildReviewsTab(int seed) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
          for (final review in sampleReviews(offset: seed))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ProfileReviewCard(review: review),
            ),
        ],
      ),
    );
  }
}
