import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';

import '../../features/feed/presentation/feed_screen.dart';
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

  void _goBranch(int index) {
    if (_menuOpen) setState(() => _menuOpen = false);
    if (index == 0 && widget.navigationShell.currentIndex == 0) {
      // Bấm lại nút Home khi đang ở Home -> cuộn lên đầu & reload feed.
      feedHomeReselectSignal.value++;
    }
    widget.navigationShell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentIndex = widget.navigationShell.currentIndex;
    // Xoay ngang: chiều cao màn thấp nên pill nổi đè giữa nội dung
    // (vd giữa ảnh Feed) và không cuộn tránh được. Khi ngang, chừa
    // hẳn vùng đáy cho pill (cách đáy 16 + pill 64 + safe area +
    // 8 khoảng thở) để nội dung nằm trọn phía trên pill; dọc giữ
    // nguyên pill nổi trên nội dung như thiết kế.
    final mediaSize = MediaQuery.sizeOf(context);
    final isLandscape = mediaSize.width > mediaSize.height;
    final contentBottomReserve = isLandscape
        ? 16.0 + 64.0 + MediaQuery.paddingOf(context).bottom + 8.0
        : 0.0;

    // Icon status bar: theo độ sáng nền màn đang xem (sáng -> icon
    // tối, tối -> icon sáng), riêng tab Bản đồ luôn icon tối vì tile
    // bản đồ sáng kể cả khi app đang dark mode.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: currentIndex == 1
          ? SystemUiOverlayStyle.dark
          : (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark),
      child: Scaffold(
        // Banner offline nằm trên cùng mọi màn trong shell; khi có
        // mạng và không có thao tác chờ thì banner tự ẩn (SizedBox.shrink).
        body: Column(
          children: [
            const OfflineBanner(),
            Expanded(
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: contentBottomReserve),
                    child: widget.navigationShell,
                  ),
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
                  // Nằm trên thanh pill nổi (bottom 96 = pill 64 + cách 16).
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 96,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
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
                          : const SizedBox.shrink(
                              key: ValueKey('plus-menu-closed'),
                            ),
                    ),
                  ),
                  // Thanh điều hướng nổi dạng capsule pill, có nhãn chữ
                  // nhỏ dưới icon để người dùng lần đầu không phải đoán.
                  // Vẽ sau lớp mờ nên luôn nhìn thấy và bấm được khi menu mở.
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 16,
                    child: SafeArea(
                      top: false,
                      child: AnimatedOpacity(
                        opacity: _menuOpen ? 0.9 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          height: 64,
                          decoration: BoxDecoration(
                            color:
                                (isDark ? AppColors.darkSurface : Colors.white)
                                    .withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : AppColors.lightBorder,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _NavItem(
                                label: AppStrings.of(context, 'navHome'),
                                icon: LucideIcons.house,
                                selected: currentIndex == 0,
                                onTap: () => _goBranch(0),
                              ),
                              _NavItem(
                                label: AppStrings.of(context, 'navMap'),
                                icon: LucideIcons.map,
                                selected: currentIndex == 1,
                                onTap: () => _goBranch(1),
                              ),
                              // Nút + hồng ở giữa; mở menu thì đổi thành X.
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
                                        color:
                                            (_menuOpen
                                                    ? AppColors.dangerRed
                                                    : AppColors.accentPink)
                                                .withValues(alpha: 0.35),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _menuOpen
                                        ? LucideIcons.x
                                        : LucideIcons.plus,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                              _NavItem(
                                label: AppStrings.of(context, 'navChat'),
                                icon: LucideIcons.message_circle,
                                selected: currentIndex == 2,
                                onTap: () => _goBranch(2),
                              ),
                              _NavItem(
                                label: AppStrings.of(context, 'navProfile'),
                                icon: LucideIcons.user,
                                selected: currentIndex == 3,
                                onTap: () => _goBranch(3),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mục điều hướng trong pill: icon + nhãn chữ nhỏ.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  /// Tên tab theo ngôn ngữ đã chọn, hiện dưới icon và dùng cho
  /// trình đọc màn hình / semantics.
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.accentPink
        : AppColors.textSecondary(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          width: 52,
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menu cộng gồm đúng 4 mục:
/// Check-in, Thêm chi tiêu, Tham gia chuyến đi, Tạo lịch trình.
/// Mỗi mục là một pill trắng RỜI xếp dọc trên nền mờ, không mô tả phụ.
class _PlusActionMenu extends StatelessWidget {
  const _PlusActionMenu({super.key, required this.onSelect});

  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rows = <_MenuRow>[
      _MenuRow(
        icon: LucideIcons.camera,
        color: AppColors.accentPink,
        title: AppStrings.of(context, 'checkIn'),
        onTap: () => onSelect('/checkin'),
      ),
      _MenuRow(
        icon: LucideIcons.receipt,
        color: AppColors.primaryFilled,
        title: AppStrings.of(context, 'addExpense'),
        onTap: () => onSelect('/budget/add'),
      ),
      _MenuRow(
        icon: LucideIcons.user_plus,
        color: AppColors.greenPin,
        title: AppStrings.of(context, 'joinTrip'),
        onTap: () => onSelect('/trips/join'),
      ),
      _MenuRow(
        icon: LucideIcons.calendar_plus,
        color: const Color(0xFFF59E0B),
        title: AppStrings.of(context, 'createTrip'),
        onTap: () => onSelect('/trips/create'),
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(999),
              elevation: 8,
              shadowColor: Colors.black.withValues(alpha: 0.25),
              child: row,
            ),
          ),
      ],
    );
  }
}

/// Một pill trắng rời: icon trong vòng màu nhạt + tên mục, không mô tả phụ.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15.5,
                color: AppColors.textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
