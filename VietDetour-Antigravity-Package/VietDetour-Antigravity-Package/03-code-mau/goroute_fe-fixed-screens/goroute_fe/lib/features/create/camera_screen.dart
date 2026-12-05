import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock/mock_data.dart';
import '../../shared/widgets/toast.dart';

/// Camera trong app (phone_20): nền đen, thông báo chưa cấp quyền,
/// tab bộ lọc + chip lọc từ MockData, nút chụp / thư viện / lật camera.
/// Đây là bản mock UI — chưa gắn camera thật (audit mục 6).
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  String _selectedTab = MockData.cameraFilterTabs.first; // 'Du lịch'
  String _selectedChip = MockData.cameraFilterChips.first; // 'Gốc'

  IconData _chipIcon(String chip) {
    switch (chip) {
      case 'Gốc':
        return Icons.block;
      case 'Biển':
        return Icons.waves;
      case 'Đà Lạt':
        return Icons.terrain;
      case 'Phố cổ':
        return Icons.account_balance;
      default:
        return Icons.tune;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // X góc trên-trái.
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: IconButton(
                icon: const Icon(Icons.close, size: 30, color: Colors.white),
                onPressed: () => context.pop(),
              ),
            ),
            // Khung ngắm.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.videocam_off,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 40),
                        child: Text(
                          'Quyền camera đang tắt. Bật trong Cài đặt, hoặc chọn ảnh từ thư viện.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Hàng tab lọc.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A2A),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt_outlined, size: 18, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Chọn máy ảnh',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.keyboard_arrow_up, size: 18, color: Colors.white),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  for (final tab in MockData.cameraFilterTabs)
                    GestureDetector(
                      onTap: () => setState(() => _selectedTab = tab),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tab,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: _selectedTab == tab
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: _selectedTab == tab
                                    ? Colors.white
                                    : const Color(0xFF9CA3AF),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 2,
                              width: 28,
                              color: _selectedTab == tab
                                  ? Colors.white
                                  : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Hàng chip lọc cuộn ngang.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final chip in MockData.cameraFilterChips)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedChip = chip),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedChip == chip
                                ? Colors.white
                                : const Color(0xFF2A2A2A),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _chipIcon(chip),
                                size: 18,
                                color: _selectedChip == chip
                                    ? Colors.black
                                    : const Color(0xFF9CA3AF),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                chip,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedChip == chip
                                      ? Colors.black
                                      : const Color(0xFF9CA3AF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Hàng điều khiển dưới.
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _controlButton(
                    icon: Icons.image_outlined,
                    onTap: () {},
                  ),
                  GestureDetector(
                    onTap: () => showAddedToast(context, message: 'Đã chụp (mock)'),
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9CA3AF),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF2A2A2A), width: 4),
                      ),
                    ),
                  ),
                  _controlButton(
                    icon: Icons.flip_camera_ios_outlined,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, size: 26, color: Colors.white),
      ),
    );
  }
}
