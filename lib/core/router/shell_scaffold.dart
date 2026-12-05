import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';
import '../localization/app_strings.dart';
import '../offline/offline_banner.dart';
import '../theme/app_colors.dart';

class ShellScaffold extends StatefulWidget {
  const ShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<ShellScaffold> createState() => _ShellScaffoldState();
}

class _ShellScaffoldState extends State<ShellScaffold> {
  bool _menuOpen = false;

  void _toggleMenu() => setState(() => _menuOpen = !_menuOpen);

  void _onSelectPlusAction(String route) {
    setState(() => _menuOpen = false);
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final currentIndex = widget.navigationShell.currentIndex;

    return Scaffold(
      // Banner offline (P1-10) nằm trên cùng mọi màn trong shell; khi có
      // mạng và không có thao tác chờ thì banner tự ẩn (SizedBox.shrink).
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: Stack(
              children: [
                widget.navigationShell,
          // Lớp mờ phủ toàn bộ vùng body, mờ dần khi mở/đóng menu.
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _menuOpen ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_menuOpen,
                child: GestureDetector(
                  onTap: _toggleMenu,
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.52),
                  ),
                ),
              ),
            ),
          ),
          // Menu trượt lên từ dưới + fade khi mở, thu lại khi đóng.
          Positioned(
            left: 24,
            right: 24,
            bottom: 20,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position:
                      Tween<Offset>(
                        begin: const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(animation),
                  child: child,
                ),
              ),
              child: _menuOpen
                  ? _PlusActionMenu(
                      key: const ValueKey('plus-menu'),
                      onSelect: _onSelectPlusAction,
                    )
                  : const SizedBox.shrink(key: ValueKey('plus-menu-closed')),
            ),
          ),
        ],
      ),
          ),
        ],
      ),
      // Khi menu mở, thanh nav mờ đi (lớp mờ ở body không phủ được
      // bottomNavigationBar nên nav được fade riêng).
      bottomNavigationBar: SafeArea(
        top: false,
        child: AnimatedOpacity(
          opacity: _menuOpen ? 0.35 : 1,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: barBg,
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppColors.lightBorder,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: LucideIcons.house,
                  label: AppStrings.of(context, 'navHome'),
                  selected: currentIndex == 0,
                  onTap: () {
                    if (_menuOpen) setState(() => _menuOpen = false);
                    widget.navigationShell.goBranch(0);
                  },
                ),
                _NavItem(
                  icon: LucideIcons.map,
                  label: AppStrings.of(context, 'navMap'),
                  selected: currentIndex == 1,
                  onTap: () {
                    if (_menuOpen) setState(() => _menuOpen = false);
                    widget.navigationShell.goBranch(1);
                  },
                ),
                // Nút + hồng ở giữa: xoay 90° thành X đỏ + thu nhỏ nhẹ
                // khi menu mở (mục 14.7).
                GestureDetector(
                  onTap: _toggleMenu,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _menuOpen
                          ? AppColors.dangerRed
                          : AppColors.accentPink,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_menuOpen
                                  ? AppColors.dangerRed
                                  : AppColors.accentPink)
                              .withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: AnimatedRotation(
                      // + xoay 45° (0.125 vòng) thành ×, không phải 90°
                      // (dấu + xoay 90° vẫn y hệt dấu +).
                      turns: _menuOpen ? 0.125 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: AnimatedScale(
                        scale: _menuOpen ? 0.9 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(
                          LucideIcons.plus,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
                _NavItem(
                  icon: LucideIcons.message_circle,
                  label: AppStrings.of(context, 'navChat'),
                  selected: currentIndex == 2,
                  onTap: () {
                    if (_menuOpen) setState(() => _menuOpen = false);
                    widget.navigationShell.goBranch(2);
                  },
                ),
                _NavItem(
                  icon: LucideIcons.user,
                  label: AppStrings.of(context, 'navProfile'),
                  selected: currentIndex == 3,
                  onTap: () {
                    if (_menuOpen) setState(() => _menuOpen = false);
                    widget.navigationShell.goBranch(3);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accentPink : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Đúng 4 mục theo ảnh chụp thật mục 14.7:
/// Check-in, Thêm chi tiêu, Tham gia chuyến đi, Tạo lịch trình.
class _PlusActionMenu extends StatefulWidget {
  const _PlusActionMenu({super.key, required this.onSelect});

  final ValueChanged<String> onSelect;

  @override
  State<_PlusActionMenu> createState() => _PlusActionMenuState();
}

class _PlusActionMenuState extends State<_PlusActionMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rows = <_MenuRow>[
      _MenuRow(
        icon: LucideIcons.camera,
        color: AppColors.accentPink,
        title: 'Check-in',
        subtitle: 'Ghi lại địa điểm & nhận sao thưởng',
        onTap: () => widget.onSelect('/checkin'),
      ),
      _MenuRow(
        icon: LucideIcons.receipt,
        color: AppColors.greenPin,
        title: 'Thêm chi tiêu',
        subtitle: 'Ghi chi phí & chia tiền nhóm',
        onTap: () => widget.onSelect('/budget/add'),
      ),
      _MenuRow(
        icon: LucideIcons.ticket,
        color: AppColors.primary,
        title: 'Tham gia chuyến đi',
        subtitle: 'Nhập mã mời để vào chuyến đi',
        onTap: () => widget.onSelect('/trips/join'),
      ),
      _MenuRow(
        icon: LucideIcons.route,
        color: const Color(0xFFF59E0B),
        title: 'Tạo lịch trình',
        subtitle: 'Chọn điểm đến & lên kế hoạch ngày',
        onTap: () => widget.onSelect('/trips/create'),
      ),
    ];
    return Material(
      color: isDark ? AppColors.darkCard : Colors.white,
      borderRadius: BorderRadius.circular(24),
      elevation: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows.length; i++)
              _StaggeredRow(controller: _controller, index: i, child: rows[i]),
          ],
        ),
      ),
    );
  }
}

/// Một dòng menu hiện dần + trượt lên, mỗi dòng lệch nhau một nhịp
/// (Interval theo index) để tạo hiệu ứng stagger.
class _StaggeredRow extends StatelessWidget {
  const _StaggeredRow({
    required this.controller,
    required this.index,
    required this.child,
  });

  final AnimationController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final t = CurvedAnimation(
          parent: controller,
          curve: Interval(
            index * 0.12,
            0.4 + index * 0.12,
            curve: Curves.easeOut,
          ),
        ).value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    );
  }
}
