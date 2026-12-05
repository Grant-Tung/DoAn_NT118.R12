import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The 4-option create menu opened by the center + button (phone_13).
/// Options (exactly, no "Đăng bài"):
/// - Check-in (camera, green) -> /checkin
/// - Thêm chi tiêu (receipt, blue) -> /expense
/// - Tham gia chuyến đi (person+, amber) -> /join-trip
/// - Tạo lịch trình (calendar+gear, blue) -> /create-trip
class PlusMenu extends StatelessWidget {
  const PlusMenu({super.key, required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MenuItem(
          icon: Icons.camera_alt_outlined,
          iconColor: const Color(0xFF22A06B),
          iconBg: const Color(0xFFE6F7EE),
          label: 'Check-in',
          onTap: () {
            onClose();
            context.go('/checkin');
          },
        ),
        const SizedBox(height: 12),
        _MenuItem(
          icon: Icons.receipt_long_outlined,
          iconColor: const Color(0xFF3B82F6),
          iconBg: const Color(0xFFE8F0FE),
          label: 'Thêm chi tiêu',
          onTap: () {
            onClose();
            context.go('/expense');
          },
        ),
        const SizedBox(height: 12),
        _MenuItem(
          icon: Icons.person_add_alt_outlined,
          iconColor: const Color(0xFFD97706),
          iconBg: const Color(0xFFFEF3C7),
          label: 'Tham gia chuyến đi',
          onTap: () {
            onClose();
            context.go('/join-trip');
          },
        ),
        const SizedBox(height: 12),
        _MenuItem(
          icon: Icons.calendar_month_outlined,
          iconColor: const Color(0xFF3B82F6),
          iconBg: const Color(0xFFE8F0FE),
          label: 'Tạo lịch trình',
          onTap: () {
            onClose();
            context.go('/create-trip');
          },
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        elevation: 6,
        shadowColor: Colors.black26,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
