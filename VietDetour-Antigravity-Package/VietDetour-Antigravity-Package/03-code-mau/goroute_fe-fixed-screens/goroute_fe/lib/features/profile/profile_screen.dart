import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock/mock_data.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/pengoo_avatar.dart';
import '../../shared/widgets/sky_background.dart';
import '../../shared/widgets/toast.dart';

/// Tab Profile thật (phone_16, spec §14.8).
/// KHÔNG có Passport, KHÔNG có số trips/check-ins, KHÔNG có 4 ô
/// Ví/Thông báo/Sao/500 — tất cả những thứ đó thuộc màn hình Cài đặt.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SkyBackground(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: tên + icon ví / bánh răng ở góc phải.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          MockData.myName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _CircleIconButton(
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () =>
                            showAddedToast(context, message: 'Ví (mock)'),
                      ),
                      const SizedBox(width: 10),
                      _CircleIconButton(
                        icon: Icons.settings_outlined,
                        onTap: () => context.go('/profile/settings'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Handle + bút chì.
                  Row(
                    children: [
                      Text(
                        MockData.myHandle,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.grey,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => showAddedToast(
                          context,
                          message: 'Chỉnh sửa hồ sơ (mock)',
                        ),
                        child: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Avatar + pill sao + bio.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Avatar: vòng tròn gradient xanh, chữ "TC".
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
                            child: const Text(
                              'TC',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: GestureDetector(
                              onTap: () => showAddedToast(
                                context,
                                message: 'Đổi ảnh đại diện (mock)',
                              ),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.skyBottom,
                                    width: 2,
                                  ),
                                  boxShadow: AppColors.cardShadow,
                                ),
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                  color: AppColors.ink,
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
                            // Pill trắng "★0".
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: AppColors.cardShadow,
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
                                    '${MockData.myStars}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              MockData.myBio,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.45,
                                color: AppColors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Nút "Viết bài" — chỗ đăng bài duy nhất.
                  GestureDetector(
                    onTap: () =>
                        showAddedToast(context, message: 'Viết bài (mock)'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_note_outlined,
                            size: 20,
                            color: AppColors.ink,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Viết bài',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),
                  // Empty state.
                  const Center(
                    child: PengooAvatar(size: 120),
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Chưa có bài đăng',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Center(
                    child: Text(
                      'Chuyến đi và đánh giá sẽ hiển thị tại đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Nút chat Pengoo nổi, góc dưới-phải trên nav.
            Positioned(
              right: 16,
              bottom: 120,
              child: GestureDetector(
                onTap: () => showAddedToast(
                  context,
                  message: 'Chat với Pengoo (mock)',
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: AppColors.cardShadow,
                      ),
                      padding: const EdgeInsets.all(7),
                      child: const PengooAvatar(size: 42),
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

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: AppColors.cardShadow,
        ),
        child: Icon(icon, size: 22, color: AppColors.ink),
      ),
    );
  }
}
