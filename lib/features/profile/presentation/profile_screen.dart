import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/env_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../../auth/application/auth_provider.dart';
import '../../checkins/application/my_checkins_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/presentation/post_card.dart';
import '../../quest/application/quest_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/profile_provider.dart';

/// Tab Profile thật: đơn giản, có nút "Viết bài",
/// KHÔNG có Passport 18/34 tỉnh và KHÔNG gộp màn Cài đặt.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Tab đang chọn: 0 Bài đăng · 1 Chuyến đi · 2 Check-in · 3 Đã lưu · 4 Quest.
  int _tab = 0;

  void _openWritePostSheet(
    BuildContext context,
    WidgetRef ref,
    String userName,
  ) {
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
  void _openEditProfileSheet(
    BuildContext context,
    String currentName,
    String currentBio,
  ) {
    final nameCtrl = TextEditingController(text: currentName);
    final bioCtrl = TextEditingController(
      text: currentBio.startsWith('Thêm vài dòng') ? '' : currentBio,
    );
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
            const Text(
              'Chỉnh sửa hồ sơ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên hiển thị',
              ),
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
                showTopAppToast(
                  context,
                  ok ? 'Đã lưu hồ sơ' : 'Lưu hồ sơ thất bại.',
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final profile = ref.watch(profileProvider).profile;
    final referral = ref.watch(profileProvider).referralStatus;
    final posts = ref.watch(feedProvider).posts;
    final trips = ref.watch(tripListProvider);

    final displayName =
        profile?.displayName.isNotEmpty ?? false
            ? profile!.displayName
            : (user?.displayName ?? 'Công Tùng');
    final handle = (profile?.username.isNotEmpty ?? false)
        ? '@${profile!.username}'
        : user != null
            ? '@${user.username}'
            : '@congtung.di';
    final stars = profile?.stars ?? user?.stars ?? 0;
    final rawBio = profile?.bio ?? user?.bio ?? '';
    final bio = rawBio.isNotEmpty
        ? rawBio
        : 'Thêm vài dòng giới thiệu và liên kết mạng xã hội để mọi người biết thêm về bạn.';
    final myPosts = posts.where((p) => p.authorName == displayName).toList();
    // Thống kê lấy từ server (GET /users/me); chưa tải được thì dùng
    // số local (số trip từ tripListProvider).
    final tripCount = profile?.tripCount ?? trips.length;
    final checkinCount = profile?.checkinCount ?? 0;
    final reviewCount = profile?.reviewCount ?? 0;
    // Avatar server trả dạng /uploads/avatars/... -> ghép base URL để
    // hiển thị; chưa có avatar thì dùng ảnh mặc định.
    final rawAvatar = profile?.avatarUrl ?? user?.avatarUrl ?? '';
    final avatarPath = rawAvatar.startsWith('http') ||
            rawAvatar.startsWith('assets/')
        ? rawAvatar
        : rawAvatar.startsWith('/uploads')
            ? '${EnvConfig.apiBaseUrl}$rawAvatar'
            : AppImages.profileCongTung;

    return Scaffold(
      body: SkyBackground(
        child: Stack(
          children: [
            SingleChildScrollView(
              // Đệm dưới 200 để nội dung cuối (thẻ "Giới thiệu bạn bè")
              // cuộn được lên hẳn trên nút chat Grunt nổi — trước đây
              // nút này bị bỏ vì đè lên nút "Nhập mã" khi cuộn tới
              // cuối; nay khôi phục bong bóng chat Grunt nổi ở Hồ sơ
              // và chừa khoảng trống thay vì bỏ nút.
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleIconButton(
                        icon: Icons.account_balance_wallet_outlined,
                        size: 40,
                        onTap: () => context.push('/wallet'),
                      ),
                      const SizedBox(width: 10),
                      CircleIconButton(
                        icon: Icons.settings_outlined,
                        size: 40,
                        onTap: () => context.push('/profile/settings'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        handle,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () =>
                            _openEditProfileSheet(context, displayName, rawBio),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AppAvatar(
                            imagePath: avatarPath,
                            name: displayName,
                            color: AppColors.primary,
                            radius: 48,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: GestureDetector(
                              onTap: _pickAvatar,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.cardBg(context),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.screenBg(context),
                                    width: 2,
                                  ),
                                  boxShadow: AppColors.isDark(context)
                                      ? null
                                      : AppColors.cardShadow,
                                ),
                                child: Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.cardBg(context),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: AppColors.isDark(context)
                                    ? null
                                    : AppColors.cardShadow,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 18,
                                    color: AppColors.starAmber,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$stars',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              bio,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.45,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Thống kê từ server (GET /users/me). Server không trả
                  // followers và hạng nên 2 mục này không hiển thị.
                  // Mỗi mục Expanded + chữ căn giữa để đủ 4 mục vừa mọi
                  // chiều rộng màn hình (trước đây mục "Sao" bị cắt mép).
                  Row(
                    children: [
                      Expanded(
                        child: _StatItem(label: 'Chuyến đi', value: '$tripCount'),
                      ),
                      Expanded(
                        child: _StatItem(label: 'Check-in', value: '$checkinCount'),
                      ),
                      Expanded(
                        child: _StatItem(label: 'Đánh giá', value: '$reviewCount'),
                      ),
                      Expanded(
                        child: _StatItem(label: 'Sao', value: '$stars'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _ReferralCard(
                    myCode: (referral?.myCode.isNotEmpty ?? false)
                        ? referral!.myCode
                        : (profile?.referralCode.isNotEmpty ?? false)
                            ? profile!.referralCode
                            : 'TP-CONGTUNG',
                    invitedCount: referral?.invitedCount ?? 0,
                    appliedCode: referral?.appliedCode,
                    onApply: (code) async {
                      final err = await ref
                          .read(profileProvider.notifier)
                          .applyReferralCode(code);
                      if (!mounted) return;
                      showTopAppToast(
                        context,
                        err == null
                            ? 'Đã nhập mã giới thiệu'
                            : 'Nhập mã thất bại: $err',
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  // Nút "Viết bài" — chỗ đăng bài
                  GestureDetector(
                    onTap: () => _openWritePostSheet(context, ref, displayName),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: AppColors.isDark(context)
                            ? null
                            : AppColors.cardShadow,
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
                  const SizedBox(height: 24),
                  // 5 tab: Bài đăng / Chuyến đi / Check-in / Đã lưu / Quest.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry
                            in const [
                              'Bài đăng',
                              'Chuyến đi',
                              'Check-in',
                              'Đã lưu',
                              'Quest',
                            ].asMap().entries)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(entry.value),
                              selected: _tab == entry.key,
                              onSelected: (_) =>
                                  setState(() => _tab = entry.key),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildTabContent(context, trips, myPosts),
                ],
              ),
            ),
            // Bong bóng chat Grunt nổi góc dưới-phải:
            // chạm vào mở tab Trò chuyện (thread Grunt ở đầu danh
            // sách). Đặt trên thanh bottom bar (bottom: 112) và đệm
            // cuộn dưới 200 để không đè lên thẻ "Giới thiệu bạn bè".
            Positioned(
              right: 16,
              bottom: 112,
              child: GestureDetector(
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
                          color: AppColors.primary,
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
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context,
    List<Trip> trips,
    List<dynamic> myPosts,
  ) {
    switch (_tab) {
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Chuyến đi của bạn (${trips.length})',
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
            // Lối vào màn nhìn lại trip đã qua.
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/lookback'),
                icon: const Icon(Icons.history_outlined, size: 18),
                label: const Text('Nhìn lại chuyến đi đã qua'),
              ),
            ),
            const SizedBox(height: 8),
            // đang tải trip thì spinner, không hiện "Chưa có
            // chuyến đi nào" giả như trước đây.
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
                  borderRadius: BorderRadius.circular(18),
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
              ...trips.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: AppColors.cardBg(context),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => context.push('/trips/${t.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.map_outlined,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${t.dateRangeLabel} · ${t.dayCount} ngày · Tổng ${formatVndShort(t.totalExpenseVnd)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              color: AppColors.textSecondary(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      case 2:
        // Lịch sử check-in của tôi (GET /checkins/mine — nối ở đợt sửa
        // tổng 05/12/2026); chưa có thì giữ empty state + nút đi check-in.
        final myCheckins = ref.watch(myCheckinsProvider);
        if (myCheckins.isLoading) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 32),
              child: CircularProgressIndicator(),
            ),
          );
        }
        if (myCheckins.checkins.isNotEmpty) {
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: myCheckins.checkins.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final c = myCheckins.checkins[i];
              final photo = c.photoUrls.isNotEmpty ? c.photoUrls.first : null;
              final date = c.createdAt;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: photo != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppImage(
                          path: photo.startsWith('/')
                              ? '${EnvConfig.apiBaseUrl}$photo'
                              : photo,
                          width: 52,
                          height: 52,
                        ),
                      )
                    : const CircleAvatar(
                        child: Icon(Icons.place_outlined),
                      ),
                title: Text(
                  c.caption?.isNotEmpty ?? false
                      ? c.caption!
                      : 'Check-in tại ${c.placeId}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (c.starsAwarded > 0) '+${c.starsAwarded} sao',
                    if (date != null)
                      '${date.day}/${date.month}/${date.year}',
                    if (c.locationVerified) 'Đã xác thực vị trí',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/place/${c.placeId}'),
              );
            },
          );
        }
        return Column(
          children: [
            const SizedBox(height: 8),
            const Center(child: GruntMascot(size: 96)),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Chưa có check-in nào',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Bạn chưa check-in ở đâu cả. Check-in để lưu lại những nơi đã đến.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/checkin'),
              child: const Text('Check-in ngay'),
            ),
          ],
        );
      case 3:
        final saved = ref.watch(savedPlacesProvider);
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.push('/saved-collections'),
                icon: const Icon(Icons.collections_bookmark_outlined),
                label: const Text('Bộ sưu tập'),
              ),
            ),
            saved.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (_, _) => const Text('Không tải được địa điểm đã lưu.'),
          data: (places) {
            if (places.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa lưu địa điểm nào.'),
              );
            }
            return Column(
              children: places
                  .map(
                    (p) => Card(
                      child: ListTile(
                        leading: AppImage(
                          path: p.image,
                          width: 48,
                          height: 48,
                          borderRadius: 8,
                        ),
                        title: Text(p.name),
                        subtitle: Text('${p.city} · ${p.rating} ★'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/place/${p.id}'),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
            ),
          ],
        );
      case 4:
        final quests = ref.watch(questProvider).quests;
        if (quests.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Chưa tham gia quest nào.'),
          );
        }
        return Column(
          children: quests
              .map(
                (q) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(q.title),
                    subtitle: Text('Thưởng ${q.rewardStars} sao'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/quests'),
                  ),
                ),
              )
              .toList(),
        );
      case 0:
      default:
        if (myPosts.isEmpty) {
          return Column(
            children: [
              const Center(child: GruntMascot(size: 96)),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'Chưa có bài đăng',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Đánh giá và bài viết sẽ hiển thị tại đây.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          children: myPosts
              .map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: PostCard(
                    post: p,
                    onTap: () => context.push('/home/post/${p.id}'),
                    onLike: () =>
                        ref.read(feedProvider.notifier).toggleLike(p.id),
                  ),
                ),
              )
              .toList(),
        );
    }
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }
}

/// Thẻ giới thiệu bạn bè: mã của tôi (chạm để sao chép) + nhập mã của
/// người khác. Backend không cộng sao thưởng khi nhập mã (xem
/// money.py apply_referral_code) nên UI không hứa thưởng sao.
class _ReferralCard extends StatefulWidget {
  const _ReferralCard({
    required this.myCode,
    required this.invitedCount,
    this.appliedCode,
    required this.onApply,
  });

  final String myCode;
  final int invitedCount;
  final String? appliedCode;
  final Future<void> Function(String code) onApply;

  @override
  State<_ReferralCard> createState() => _ReferralCardState();
}

class _ReferralCardState extends State<_ReferralCard> {
  final _codeCtrl = TextEditingController();
  bool _applying = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tiêu đề + số người đã nhập mã để riêng 2 dòng: dòng đếm dài
          // ("N người đã nhập mã của bạn") từng tràn 37px khi để chung
          // một Row với Spacer ở màn hẹp.
          Row(
            children: [
              const Icon(Icons.group_add_outlined, size: 18),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Giới thiệu bạn bè',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.invitedCount} người đã nhập mã của bạn',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              if (widget.myCode.isEmpty) return;
              Clipboard.setData(ClipboardData(text: widget.myCode));
              showTopAppToast(context, 'Đã sao chép mã ${widget.myCode}');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.screenBg(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.myCode.isEmpty
                          ? 'Chưa có mã giới thiệu'
                          : 'Mã của bạn: ${widget.myCode}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.copy, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (widget.appliedCode != null)
            Text(
              'Bạn đã nhập mã: ${widget.appliedCode}',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Nhập mã giới thiệu của bạn bè',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _applying
                      ? null
                      : () async {
                          final code = _codeCtrl.text.trim();
                          if (code.isEmpty) return;
                          setState(() => _applying = true);
                          await widget.onApply(code);
                          if (mounted) setState(() => _applying = false);
                        },
                  child: const Text('Nhập mã'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
