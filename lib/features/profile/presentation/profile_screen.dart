import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/env_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../auth/application/auth_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/data/feed_models.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/profile_provider.dart';
import '../data/profile_sample_data.dart';
import 'profile_blogger_widgets.dart';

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

  void _openWritePostSheet(String userName) {
    final placeCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    var category = 'Đồ uống';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                'Viết bài',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: placeCtrl,
                decoration: const InputDecoration(labelText: 'Tên địa điểm *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressCtrl,
                decoration: const InputDecoration(labelText: 'Địa chỉ'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                items: const [
                  DropdownMenuItem(value: 'Đồ uống', child: Text('Đồ uống')),
                  DropdownMenuItem(value: 'Nhà hàng', child: Text('Nhà hàng')),
                  DropdownMenuItem(
                    value: 'Tham quan',
                    child: Text('Tham quan'),
                  ),
                  DropdownMenuItem(value: 'Lưu trú', child: Text('Lưu trú')),
                  DropdownMenuItem(
                    value: 'Chuyến đi',
                    child: Text('Chuyến đi'),
                  ),
                ],
                onChanged: (v) =>
                    setSheetState(() => category = v ?? 'Đồ uống'),
                decoration: const InputDecoration(labelText: 'Danh mục'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: captionCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Chia sẻ cảm nhận...',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (placeCtrl.text.trim().isEmpty) return;
                  ref
                      .read(feedProvider.notifier)
                      .createPost(
                        authorName: userName,
                        placeName: placeCtrl.text.trim(),
                        address: addressCtrl.text.trim().isEmpty
                            ? 'Việt Nam'
                            : addressCtrl.text.trim(),
                        category: category,
                        caption: captionCtrl.text.trim().isEmpty
                            ? 'Trải nghiệm tuyệt vời!'
                            : captionCtrl.text.trim(),
                      );
                  Navigator.pop(ctx);
                  showTopAppToast(context, 'Đã đăng bài');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: const Text(
                  'Đăng bài',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sheet chỉnh sửa hồ sơ (tên hiển thị + bio) — PATCH /users/me.
  void _openEditProfileSheet(String currentName, String currentBio) {
    final nameCtrl = TextEditingController(text: currentName);
    final bioCtrl = TextEditingController(text: currentBio);
    showModalBottomSheet<void>(
      context: context,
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
              'Chỉnh sửa hồ sơ',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên hiển thị'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bioCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Giới thiệu'),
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
              child: const Text('Lưu'),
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
    final profile = ref.watch(profileProvider).profile;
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
    final tripCount = [
      profile?.tripCount ?? 0,
      trips.length,
      6,
    ].reduce((a, b) => a > b ? a : b);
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
    // chưa có avatar thì dùng ảnh demo Công Tùng.
    final rawAvatar = profile?.avatarUrl ?? user?.avatarUrl ?? '';
    final avatarPath =
        rawAvatar.startsWith('http') || rawAvatar.startsWith('assets/')
        ? rawAvatar
        : rawAvatar.startsWith('/uploads')
        ? '${EnvConfig.apiBaseUrl}$rawAvatar'
        : AppImages.profileCongTung;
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
        locationLine: '$location · $provinceCount tỉnh đã đi',
        bio: bio,
        isVerified: profile?.isVerified ?? true,
        onAvatarTap: _pickAvatar,
        coverActions: [
          ProfileCoverButton(
            icon: Icons.account_balance_wallet_outlined,
            tooltip: 'Ví',
            onTap: () => context.push('/wallet'),
          ),
          ProfileCoverButton(
            icon: Icons.settings_outlined,
            tooltip: 'Cài đặt',
            onTap: () => context.push('/profile/settings'),
          ),
        ],
        avatarActions: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProfileActionButton(
              label: 'Chỉnh sửa',
              icon: Icons.edit_outlined,
              onTap: () => _openEditProfileSheet(displayName, rawBio),
            ),
            const SizedBox(width: 8),
            ProfileActionIconButton(
              icon: Icons.share_outlined,
              tooltip: 'Chia sẻ',
              onTap: () => _shareProfile(username),
            ),
          ],
        ),
        statsBuilder: (selectTab) => ProfileStatsCard(
          stats: [
            ProfileStat(
              label: 'Bài viết',
              value: '$postCount',
              onTap: () => selectTab(0),
            ),
            ProfileStat(
              label: 'Chuyến đi',
              value: '$tripCount',
              onTap: () => selectTab(1),
            ),
            ProfileStat(
              label: 'Tỉnh',
              value: '$provinceCount',
              onTap: () => context.push('/passport'),
            ),
            ProfileStat(label: 'Theo dõi', value: followerLabel),
          ],
        ),
        headerExtra: Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _openWritePostSheet(displayName),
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
                      'Viết bài',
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
        tabLabels: const ['Bài viết', 'Chuyến đi', 'Đã lưu', 'Đánh giá'],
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
    return ProfilePhotoGrid(tiles: tiles, authorName: displayName);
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
                  'Chuyến đi của bạn (${trips.length})',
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
                child: const Text('Xem tất cả'),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/lookback'),
              icon: const Icon(Icons.history_outlined, size: 18),
              label: const Text('Nhìn lại chuyến đi đã qua'),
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
                label: 'Địa điểm',
                selected: _savedGroup == 0,
                onTap: () => setState(() => _savedGroup = 0),
              ),
              ProfileGroupChip(
                label: 'Quán ăn',
                selected: _savedGroup == 1,
                onTap: () => setState(() => _savedGroup = 1),
              ),
              TextButton.icon(
                onPressed: () => context.push('/saved-collections'),
                icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
                label: const Text('Bộ sưu tập'),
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

  /// Tab Đánh giá: review đã viết (dữ liệu mẫu của Công Tùng).
  Widget _buildReviewsTab() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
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
