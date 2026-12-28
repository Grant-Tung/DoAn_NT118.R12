import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/env_config.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../auth/application/auth_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../explore/application/review_provider.dart';
import '../../feed/data/feed_models.dart';
import '../../feed/presentation/post_composer_sheet.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/profile_provider.dart';
import '../data/profile_sample_data.dart';
import 'profile_blogger_widgets.dart';

/// Số chuyến ở ô thống kê hồ sơ: đúng độ dài danh sách chuyến hiển
/// thị trong tab Chuyến đi. Hàm thuần để test hồi quy.
int profileTripCount(List<Trip> trips) => trips.length;

/// Tab Profile của mình theo bố cục travel blogger: ảnh bìa, avatar
/// chồng mép bìa, card thống kê 4 cột và 4 tab dính đầu trang
/// (Bài viết / Chuyến đi / Đã lưu / Đánh giá).
/// Mục giới thiệu bạn bè đã chuyển sang Cài đặt.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Nhóm đang chọn trong tab Đã lưu: 0 Địa điểm · 1 Quán ăn.
  int _savedGroup = 0;

  /// Mở màn soạn bài kiểu Threads (khung ảnh 4:5): đăng xong bài hiện
  /// ngay đầu Feed và trong tab Bài viết, lưu local ở `tp_v1_posts`.
  Future<void> _openWritePostSheet(
    String userName,
    String username,
    String avatarPath,
  ) async {
    final posted = await showPostComposerSheet(
      context,
      authorName: userName,
      authorHandle: '@$username',
      avatarPath: avatarPath,
    );
    if (!mounted || !posted) return;
    showTopAppToast(context, 'Đã đăng bài');
  }

  /// Sheet chỉnh sửa hồ sơ (tên hiển thị + bio) — PATCH /users/me.
  void _openEditProfileSheet(String currentName, String currentBio) {
    final nameCtrl = TextEditingController(text: currentName);
    final bioCtrl = TextEditingController(text: currentBio);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.of(context, 'editProfile'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: AppStrings.of(context, 'displayName')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bioCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: AppStrings.of(context, 'bioLabel')),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final ok = await ref
                    .read(profileProvider.notifier)
                    .updateProfile(
                      displayName: nameCtrl.text.trim(),
                      bio: bioCtrl.text.trim(),
                    );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                showTopAppToast(
                  context,
                  ok ? 'Đã lưu hồ sơ' : 'Lưu hồ sơ thất bại.',
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryFilled,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(AppStrings.of(context, 'save')),
            ),
          ],
        ),
      ),
    );
  }

  /// Đổi avatar: chọn ảnh từ thư viện rồi upload POST /users/me/avatar.
  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final ok = await ref.read(profileProvider.notifier).uploadAvatar(file);
    if (!mounted) return;
    showTopAppToast(
      context,
      ok ? 'Đã đổi ảnh đại diện' : 'Đổi ảnh đại diện thất bại.',
    );
  }

  /// Chia sẻ hồ sơ: sao chép link công khai + thông báo.
  void _shareProfile(String username) {
    final link = 'travelplanner.app/u/$username';
    Clipboard.setData(ClipboardData(text: link));
    showTopAppToast(context, 'Đã sao chép link $link');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final rawProfile = ref.watch(profileProvider).profile;
    // Chỉ dùng profile đã tải khi khớp đúng user đang đăng nhập (tránh
    // hiển thị nhầm hồ sơ tài khoản cũ khi vừa đổi tài khoản).
    final profile =
        (rawProfile != null &&
            (user == null || rawProfile.id.isEmpty || rawProfile.id == user.id))
        ? rawProfile
        : null;
    final posts = ref.watch(feedProvider).posts;
    final trips = ref.watch(tripListProvider);

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : (user?.displayName ?? 'Công Tùng');
    final username = (profile?.username.isNotEmpty ?? false)
        ? profile!.username
        : (user?.username ?? 'congtung.di');
    final rawBio = profile?.bio ?? user?.bio ?? '';
    final bio = rawBio.isNotEmpty
        ? rawBio
        : 'Hà Nội làm nhà, cuối tuần lại xách balo đi. Mê foodtour, '
              'săn mây và ghi lại chi phí thật cho từng chuyến.';
    final myPosts = posts.where((p) => p.authorName == displayName).toList();

    // Thống kê hiển thị giàu cho demo, kết hợp dữ liệu thật khi lớn hơn.
    final postCount = [
      profile?.postCount ?? 0,
      myPosts.length,
      24,
    ].reduce((a, b) => a > b ? a : b);
    // Ô "Chuyến đi" phải khớp danh sách "Chuyến đi của bạn" bên
    // dưới: cùng một nguồn tripListProvider, không lấy max với số
    // mẫu 6/profile server nữa (trước đây ô hiện 6, danh sách 4).
    final tripCount = profileTripCount(trips);
    final provinceCount = (profile?.provinceCount ?? 0) > 0
        ? profile!.provinceCount
        : 14;
    final location = (profile?.location.isNotEmpty ?? false)
        ? profile!.location
        : 'Hà Nội';
    final followerLabel = (profile?.followerLabel.isNotEmpty ?? false)
        ? profile!.followerLabel
        : '1,8N';

    // Avatar server trả dạng /uploads/avatars/... -> ghép base URL;
    // chưa có avatar thì chọn ảnh mặc định theo tài khoản đang đăng nhập.
    final rawAvatar = profile?.avatarUrl ?? user?.avatarUrl ?? '';
    final fallbackAvatar = switch (username.toLowerCase()) {
      'kimdidau' => AppImages.woman2,
      'matchaa' => AppImages.man3,
      'nhungoc' || 'nhungocnguyen' => AppImages.woman3,
      'linsie' => AppImages.woman1,
      'quyennguyen' => AppImages.woman4,
      'nghia0183' => AppImages.man1,
      _ => AppImages.profileCongTung,
    };
    final avatarPath =
        rawAvatar.startsWith('http') || rawAvatar.startsWith('assets/')
        ? rawAvatar
        : rawAvatar.startsWith('/uploads')
        ? '${EnvConfig.apiBaseUrl}$rawAvatar'
        : fallbackAvatar;
    final coverPath = (profile?.coverImage.isNotEmpty ?? false)
        ? profile!.coverImage
        : AppImages.halong;

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: BloggerProfileView(
        displayName: displayName,
        handle: '@$username',
        avatarPath: avatarPath,
        coverPath: coverPath,
        locationLine:
            '$location · ${AppStrings.of(context, 'provincesVisited').replaceFirst('{n}', '$provinceCount')}',
        bio: bio,
        isVerified: profile?.isVerified ?? true,
        onAvatarTap: _pickAvatar,
        coverActions: [
          ProfileCoverButton(
            icon: Icons.account_balance_wallet_outlined,
            tooltip: AppStrings.of(context, 'wallet'),
            onTap: () => context.push('/wallet'),
          ),
          ProfileCoverButton(
            icon: Icons.settings_outlined,
            tooltip: AppStrings.of(context, 'settings'),
            onTap: () => context.push('/profile/settings'),
          ),
        ],
        avatarActions: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProfileActionButton(
              label: AppStrings.of(context, 'editProfileShort'),
              icon: Icons.edit_outlined,
              onTap: () => _openEditProfileSheet(displayName, rawBio),
            ),
            const SizedBox(width: 8),
            ProfileActionIconButton(
              icon: Icons.share_outlined,
              tooltip: AppStrings.of(context, 'share'),
              onTap: () => _shareProfile(username),
            ),
          ],
        ),
        statsBuilder: (selectTab) => ProfileStatsCard(
          stats: [
            ProfileStat(
              label: AppStrings.of(context, 'postsSection'),
              value: '$postCount',
              onTap: () => selectTab(0),
            ),
            ProfileStat(
              label: AppStrings.of(context, 'trips'),
              value: '$tripCount',
              onTap: () => selectTab(1),
            ),
            ProfileStat(
              label: AppStrings.of(context, 'provincesStat'),
              value: '$provinceCount',
              onTap: () => context.push('/passport'),
            ),
            ProfileStat(label: AppStrings.of(context, 'follow'), value: followerLabel),
          ],
        ),
        headerExtra: Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _openWritePostSheet(displayName, username, avatarPath),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.edit_note_outlined,
                      size: 20,
                      color: AppColors.textPrimary(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppStrings.of(context, 'writePost'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        tabLabels: [
          AppStrings.of(context, 'postsSection'),
          AppStrings.of(context, 'trips'),
          AppStrings.of(context, 'savedTab'),
          AppStrings.of(context, 'reviews'),
        ],
        tabBodies: [
          _buildPostsTab(myPosts, displayName),
          _buildTripsTab(trips),
          _buildSavedTab(),
          _buildReviewsTab(),
        ],
        // Đệm đáy tránh thanh điều hướng nổi + bong bóng Grunt.
        bottomPadding:
            AppColors.shellBottomPadding +
            MediaQuery.paddingOf(context).bottom +
            72,
        floatingBubble: GestureDetector(
          onTap: () => context.go('/chat'),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  shape: BoxShape.circle,
                  boxShadow: AppColors.isDark(context)
                      ? null
                      : AppColors.cardShadow,
                ),
                child: const Center(child: GruntMascot(size: 44)),
              ),
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBrand,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.cardBg(context),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.chat_bubble,
                    size: 11,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tab Bài viết: bài thật của mình lên trước, bổ sung ô ảnh mẫu
  /// cho đủ khoảng 12 ô, không lặp 2 ảnh giống nhau cạnh nhau.
  Widget _buildPostsTab(List<FeedPost> myPosts, String displayName) {
    final tiles = <ProfilePhotoTile>[];
    for (final post in myPosts) {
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
    for (final sample in samplePhotoTiles()) {
      if (tiles.length >= 12) break;
      if (tiles.isNotEmpty && tiles.last.cover == sample.cover) continue;
      tiles.add(sample);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline,
                size: 14,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Bài viết trên trang cá nhân chỉ hiển thị với bạn bè',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        ProfilePhotoGrid(tiles: tiles, authorName: displayName),
      ],
    );
  }

  /// Tab Chuyến đi: thẻ dọc, tổng chi động từ dữ liệu chuyến thật.
  Widget _buildTripsTab(List<Trip> trips) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.of(context, 'yourTripsCount')
                      .replaceFirst('{n}', '${trips.length}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/trips'),
                child: Text(AppStrings.of(context, 'seeAll')),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/lookback'),
              icon: const Icon(Icons.history_outlined, size: 18),
              label: Text(AppStrings.of(context, 'lookbackTrips')),
            ),
          ),
          const SizedBox(height: 8),
          if (ref.watch(tripListLoadingProvider) && trips.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (trips.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
              ),
              child: Text(
                'Chưa có chuyến đi nào. Nhấn nút + để tạo lịch trình mới.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            )
          else
            for (final trip in trips)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ProfileTripCard(
                  trip: ProfileTripEntry(
                    title: trip.title,
                    metaLabel: '${trip.dateRangeLabel} · ${trip.dayCount} ngày',
                    totalLabel: formatVndTrieu(trip.totalExpenseVnd),
                    coverImage: trip.coverImage,
                    route: '/trips/${trip.id}',
                  ),
                ),
              ),
        ],
      ),
    );
  }

  /// Tab Đã lưu: 2 nhóm Địa điểm / Quán ăn, dữ liệu giàu không trống.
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
                label: AppStrings.of(context, 'restaurants'),
                selected: _savedGroup == 1,
                onTap: () => setState(() => _savedGroup = 1),
              ),
              TextButton.icon(
                onPressed: () => context.push('/saved-collections'),
                icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
                label: Text(AppStrings.of(context, 'collections')),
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

  /// Tab Đánh giá: đánh giá mình vừa viết (lưu local `tp_v1_reviews`,
  /// mới nhất trước, xóa được) rồi tới dữ liệu mẫu của Công Tùng.
  Widget _buildReviewsTab() {
    final myReviews = ref.watch(myReviewsProvider).value ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
          for (final review in myReviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ProfileReviewCard(
                    review: ProfileReviewEntry(
                      placeName: review.placeName.isEmpty
                          ? 'Địa điểm'
                          : review.placeName,
                      stars: review.overallScore,
                      content: review.text,
                      timeLabel: review.timeLabel,
                      route: '/place/${review.placeId}',
                      image: review.photoUrls.isEmpty
                          ? ''
                          : review.photoUrls.first,
                    ),
                  ),
                  TextButton.icon(
                    key: ValueKey('delete_my_review_${review.id}'),
                    onPressed: () async {
                      final error = await ref
                          .read(placeReviewsProvider.notifier)
                          .deleteReview(review.id);
                      if (!mounted) return;
                      showTopAppToast(context, error ?? 'Đã xóa đánh giá');
                    },
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Xóa đánh giá'),
                  ),
                ],
              ),
            ),
          for (final review in sampleReviews())
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ProfileReviewCard(review: review),
            ),
        ],
      ),
    );
  }
}
