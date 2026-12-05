import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../../auth/application/auth_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/presentation/post_card.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';

/// Tab Profile thật (Hình 14.16): đơn giản, có nút "Viết bài",
/// KHÔNG có Passport 18/34 tỉnh và KHÔNG gộp màn Cài đặt.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'TC';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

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
                  DropdownMenuItem(value: 'Tham quan', child: Text('Tham quan')),
                  DropdownMenuItem(value: 'Lưu trú', child: Text('Lưu trú')),
                  DropdownMenuItem(value: 'Chuyến đi', child: Text('Chuyến đi')),
                ],
                onChanged: (v) =>
                    setSheetState(() => category = v ?? 'Đồ uống'),
                decoration: const InputDecoration(labelText: 'Danh mục'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: captionCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Chia sẻ cảm nhận...'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (placeCtrl.text.trim().isEmpty) return;
                  ref.read(feedProvider.notifier).createPost(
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final posts = ref.watch(feedProvider).posts;
    final trips = ref.watch(tripListProvider);

    final displayName = user?.displayName ?? 'Tùng Công (Grunt)';
    final handle = user != null ? '@${user.username}' : '@tungnguyen1562006';
    final stars = user?.stars ?? 0;
    final rawBio = user?.bio ?? '';
    final bio = rawBio.isNotEmpty
        ? rawBio
        : 'Thêm vài dòng giới thiệu và liên kết mạng xã hội để mọi người biết thêm về bạn.';
    final myPosts = posts.where((p) => p.authorName == displayName).toList();

    return Scaffold(
      body: SkyBackground(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 120),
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
                            showTopAppToast(context, 'Chỉnh sửa hồ sơ'),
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
                          Container(
                            width: 96,
                            height: 96,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.primary,
                                  Color(0xFF2563EB),
                                ],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _initials(displayName),
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: GestureDetector(
                              onTap: () => context.push('/camera'),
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
                  // Nút "Viết bài" — chỗ đăng bài (Hình 14.16)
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
                  const SizedBox(height: 8),
                  if (trips.isEmpty)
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
                                      color: AppColors.primary.withValues(
                                        alpha: 0.14,
                                      ),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${t.dateRangeLabel} · ${t.dayCount} ngày · Tổng ${formatVndShort(t.totalExpenseVnd)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textSecondary(
                                              context,
                                            ),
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
                  const SizedBox(height: 20),
                  if (myPosts.isEmpty) ...[
                    const Center(child: PengooMascot(size: 96)),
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
                  ] else
                    ...myPosts.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: PostCard(
                          post: p,
                          onTap: () => context.push('/home/post/${p.id}'),
                          onLike: () =>
                              ref.read(feedProvider.notifier).toggleLike(p.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Nút chat Pengoo nổi góc dưới-phải (Hình 14.16)
            Positioned(
              right: 16,
              bottom: 24,
              child: GestureDetector(
                onTap: () => context.go('/chat'),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context),
                        shape: BoxShape.circle,
                        boxShadow: AppColors.isDark(context)
                            ? null
                            : AppColors.cardShadow,
                      ),
                      padding: const EdgeInsets.all(7),
                      child: const PengooMascot(size: 42),
                    ),
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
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
}
