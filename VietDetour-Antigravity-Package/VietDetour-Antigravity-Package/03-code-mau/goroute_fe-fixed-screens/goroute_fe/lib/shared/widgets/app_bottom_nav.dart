import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Floating pill bottom navigation as in the real screenshots:
/// white rounded bar floating above the content, 5 items —
/// Home, Map, CENTER pink + button (action, not a tab), Chat, avatar.
/// Active tab = pink, inactive = grey.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex, // 0 Home, 1 Map, 2 Chat, 3 Profile
    required this.onTap,
    required this.onPlusTap,
    this.plusOpen = false,
  });
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onPlusTap;
  final bool plusOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: 64,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: AppColors.navShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _NavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
            active: currentIndex == 0,
            onTap: () => onTap(0),
          ),
          _NavItem(
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            active: currentIndex == 1,
            onTap: () => onTap(1),
          ),
          // Center + button (action, not a tab). Becomes red ✕ when menu open.
          GestureDetector(
            onTap: onPlusTap,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                plusOpen ? Icons.close : Icons.add,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
          _NavItem(
            icon: Icons.chat_bubble_outline,
            activeIcon: Icons.chat_bubble,
            active: currentIndex == 2,
            onTap: () => onTap(2),
          ),
          GestureDetector(
            onTap: () => onTap(3),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFD6EAF8),
                border: Border.all(
                  color: currentIndex == 3 ? AppColors.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: const Icon(Icons.person, color: AppColors.grey, size: 24),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final IconData activeIcon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          active ? activeIcon : icon,
          size: 26,
          color: active ? AppColors.accent : AppColors.muted,
        ),
      ),
    );
  }
}
