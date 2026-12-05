import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/sky_background.dart';
import '../../shared/widgets/toast.dart';

/// Check-in 2 bước (phone_21 → phone_22).
/// Bước 1: tìm địa điểm. Bước 2: chọn địa điểm trên bản đồ + caption.
/// KHÔNG ghi con số thưởng cố định nào ở đâu (audit mục 7: con số thưởng
/// check-in trong bản Antigravity là phí mở trip mới, không phải thưởng
/// check-in). Quy tắc thưởng chỉ ghi đúng đặc tả mục 4.6:
/// "Sao thưởng theo mức xác thực, tối đa 50 sao/ngày".
class CheckinScreen extends StatefulWidget {
  const CheckinScreen({super.key});

  @override
  State<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends State<CheckinScreen> {
  int _step = 1;

  void _goStep2() => setState(() => _step = 2);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              Expanded(
                child: _step == 1 ? _buildStep1() : _buildStep2(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close, size: 28, color: AppColors.ink),
            onPressed: () => context.pop(),
          ),
          const SizedBox(width: 8),
          const Text(
            'Check-in',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Bước 1 (phone_21) ----------------

  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ảnh thu nhỏ bản đồ (giả bản đồ, không tải mạng).
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFD9EAD3), Color(0xFFA8D8EA)],
              ),
            ),
            child: const Center(
              child: Icon(Icons.location_on, size: 20, color: Color(0xFF2196F3)),
            ),
          ),
          const SizedBox(height: 20),
          // Ô tìm.
          GestureDetector(
            onTap: _goStep2,
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.cardShadow,
              ),
              child: const Row(
                children: [
                  Icon(Icons.search, size: 26, color: AppColors.grey),
                  SizedBox(width: 12),
                  Text(
                    'Tìm quán, địa danh, địa chỉ...',
                    style: TextStyle(fontSize: 15, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 2 chip viền.
          Row(
            children: [
              _outlineChip(
                icon: Icons.my_location,
                label: 'Vị trí hiện tại',
                onTap: _goStep2,
              ),
              const SizedBox(width: 8),
              _outlineChip(
                icon: Icons.add_location_alt_outlined,
                label: 'Ghim bản đồ',
                onTap: _goStep2,
              ),
            ],
          ),
          const SizedBox(height: 28),
          // Gần đây.
          const Row(
            children: [
              Icon(Icons.send, size: 20, color: AppColors.ink),
              SizedBox(width: 8),
              Text(
                'Gần đây',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Chưa bật vị trí. Bật vị trí để xem địa điểm quanh bạn, hoặc tìm theo tên ở trên.',
            style: TextStyle(fontSize: 14, color: AppColors.grey, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _outlineChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.grey.withOpacity(0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.ink),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Bước 2 (phone_22) ----------------

  Widget _buildStep2(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: GestureDetector(
            onTap: _goStep2,
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.cardShadow,
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.add_location_alt_outlined,
                    size: 26,
                    color: AppColors.muted,
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Chọn địa điểm',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.grey,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 26, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Vùng bản đồ (giả bản đồ Việt Nam, không tải mạng).
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFDCE9C8),
                          Color(0xFFBFD9C0),
                          Color(0xFFA8D8EA),
                        ],
                      ),
                    ),
                  ),
                  // Vài mảng "đất" mờ gợi hình bản đồ.
                  Positioned(
                    left: -30,
                    top: 60,
                    child: Container(
                      width: 140,
                      height: 180,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9CCB8E).withOpacity(0.55),
                        borderRadius: BorderRadius.circular(70),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -20,
                    bottom: 40,
                    child: Container(
                      width: 120,
                      height: 160,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9CCB8E).withOpacity(0.45),
                        borderRadius: BorderRadius.circular(60),
                      ),
                    ),
                  ),
                  // Avatar bạn bè: MA (xanh dương) phía bắc, LS (xanh lá) phía nam.
                  const Positioned(
                    top: 110,
                    left: 0,
                    right: 0,
                    child: Center(child: _FriendAvatar(initials: 'MA', color: Color(0xFF2196F3))),
                  ),
                  const Positioned(
                    bottom: 90,
                    left: 0,
                    right: 0,
                    child: Center(child: _FriendAvatar(initials: 'LS', color: Color(0xFF43A047))),
                  ),
                  // Chip "Thêm góc khác" góc trên-trái.
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.camera_alt_outlined, size: 18, color: Colors.white),
                          SizedBox(width: 6),
                          Text(
                            'Thêm góc khác',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Nút tải xuống + X góc trên-phải.
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Row(
                      children: [
                        _darkCircleButton(Icons.download, () {}),
                        const SizedBox(width: 8),
                        _darkCircleButton(Icons.close, () => setState(() => _step = 1)),
                      ],
                    ),
                  ),
                  // Bong bóng caption gần dưới bản đồ.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 24,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Nói gì đó về ảnh n...',
                          style: TextStyle(fontSize: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Quy tắc thưởng — đúng đặc tả mục 4.6, không ghi con số cố định.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Sao thưởng theo mức xác thực, tối đa 50 sao/ngày',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.grey),
          ),
        ),
        const SizedBox(height: 12),
        // Thanh dưới.
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Row(
            children: [
              _roundButton(
                background: AppColors.accent,
                icon: Icons.camera_alt,
                iconColor: Colors.white,
                onTap: () => context.go('/camera'),
              ),
              const SizedBox(width: 12),
              _roundButton(
                background: const Color(0xFFE5E7EB),
                icon: Icons.image_outlined,
                iconColor: AppColors.ink,
                onTap: () {},
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    showAddedToast(context, message: 'Đã check-in');
                    context.pop();
                  },
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Tiếp tục',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward, size: 20, color: AppColors.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _darkCircleButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }

  Widget _roundButton({
    required Color background,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: 26, color: iconColor),
      ),
    );
  }
}

class _FriendAvatar extends StatelessWidget {
  const _FriendAvatar({required this.initials, required this.color});
  final String initials;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: AppColors.cardShadow,
      ),
      child: Center(
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
