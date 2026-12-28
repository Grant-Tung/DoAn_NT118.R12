import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../app_update/application/app_update_provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../chat/application/chat_provider.dart';
import '../../checkins/application/my_checkins_provider.dart';
import '../../explore/application/review_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/application/moments_provider.dart';
import '../../notifications/application/notifications_provider.dart';
import '../../passport/application/passport_provider.dart';
import '../../profile/application/profile_provider.dart';
import '../../saved_items/application/saved_items_provider.dart';
import '../../saved_items/data/saved_items_repository.dart';
import '../../travel_book/application/travel_book_provider.dart';
import '../../trip_detail/application/trip_provider.dart';

/// Màn hình Cài đặt tối giản, gồm 4 nhóm: Tài khoản, Ứng dụng,
/// Dữ liệu và Giới thiệu. Ví sao và giới thiệu bạn bè nhận thưởng
/// không hiện ở màn này nữa (code của chúng vẫn giữ nguyên ở nơi khác).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Đang đặt lại dữ liệu mẫu — khóa mục bấm để không reset chồng nhau.
  bool _resettingDemoData = false;

  /// Chọn ngôn ngữ giao diện: chỉ Tiếng Việt hoặc English.
  Future<void> _showLanguagePicker(BuildContext context) async {
    final current =
        ref.read(localeProvider)?.languageCode ??
        Localizations.localeOf(context).languageCode;
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.of(context, 'language')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: const Text('Tiếng Việt'),
              value: 'vi',
              groupValue: current,
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
            RadioListTile<String>(
              title: const Text('English'),
              value: 'en',
              groupValue: current,
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != current && mounted) {
      await ref.read(localeProvider.notifier).setLocale(Locale(chosen));
    }
  }

  /// Thông tin đăng nhập của tài khoản đang dùng.
  Future<void> _showLoginInfo() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.of(context, 'loginInfo')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tên hiển thị: ${user.displayName}'),
            const SizedBox(height: 6),
            Text('Tên đăng nhập: @${user.username}'),
            const SizedBox(height: 6),
            Text('Email: ${user.email}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.of(context, 'close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final user = ref.watch(authProvider).user;
    final languageCode =
        ref.watch(localeProvider)?.languageCode ??
        Localizations.localeOf(context).languageCode;
    // Phiên bản app đang chạy; chưa kiểm tra được thì hiện bản đóng gói.
    final currentVersion =
        ref.watch(appUpdateProvider).check?.currentVersion ?? '';

    return Scaffold(
      backgroundColor: AppColors.settingsScreenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.settingsScreenBg(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          AppStrings.of(context, 'settings'),
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
      ),
      body: SingleChildScrollView(
        // Đệm đáy chuẩn shell (104 + safe area) cộng thêm 24 khoảng
        // thở: cuộn hết cỡ thì nút Đăng xuất / Xóa tài khoản nằm hẳn
        // trên thanh điều hướng nổi với khoảng trống đủ bấm thoải
        // mái, không sát mép trên pill.
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          AppColors.shellBottomPadding +
              MediaQuery.paddingOf(context).bottom +
              24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionLabel(AppStrings.of(context, 'accountSection')),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.person_outline,
                  label: AppStrings.of(context, 'personalProfile'),
                  subtitle: user == null
                      ? null
                      : '${user.displayName} · @${user.username}',
                  chevron: true,
                  // Cài đặt nằm dưới route /profile nên quay lại là
                  // về đúng trang hồ sơ.
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/profile'),
                ),
                _OptionRow(
                  icon: Icons.badge_outlined,
                  label: AppStrings.of(context, 'loginInfo'),
                  subtitle: user?.email,
                  chevron: true,
                  // Lối vào quản trị địa điểm chỉ hiện với admin demo,
                  // nằm gọn trong nhóm Tài khoản.
                  showDivider: user?.isAdmin == true,
                  onTap: _showLoginInfo,
                ),
                if (user?.isAdmin == true)
                  _OptionRow(
                    icon: Icons.admin_panel_settings_outlined,
                    label: AppStrings.of(context, 'managePlaces'),
                    chevron: true,
                    showDivider: false,
                    onTap: () => context.push('/admin/places'),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            _SectionLabel(AppStrings.of(context, 'appSection')),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.wb_sunny_outlined,
                  label: AppStrings.of(context, 'appearance'),
                  trailingWidget: _ThemePill(
                    themeMode: themeMode,
                    onChanged: (m) =>
                        ref.read(themeProvider.notifier).setThemeMode(m),
                  ),
                ),
                _OptionRow(
                  icon: Icons.translate,
                  label: AppStrings.of(context, 'language'),
                  trailingText: languageCode == 'en' ? 'English' : 'Tiếng Việt',
                  onTap: () => _showLanguagePicker(context),
                ),
                _OptionRow(
                  icon: Icons.notifications_outlined,
                  label: AppStrings.of(context, 'notifications'),
                  chevron: true,
                  showDivider: false,
                  onTap: () => context.push('/notifications'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _SectionLabel(AppStrings.of(context, 'dataSection')),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.restart_alt,
                  label: AppStrings.of(context, 'resetDemoData'),
                  subtitle: AppStrings.of(context, 'resetDemoDataSub'),
                  // Mô tả dài: cho xuống dòng hết, không cắt "..."
                  // như các subtitle ngắn khác.
                  subtitleMaxLines: null,
                  chevron: true,
                  showDivider: false,
                  trailingWidget: _resettingDemoData
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _resettingDemoData
                      ? null
                      : () => _confirmResetDemoData(),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _SectionLabel(AppStrings.of(context, 'aboutSection')),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.info_outline,
                  label: AppStrings.of(context, 'appVersion'),
                  trailingText:
                      'v${currentVersion.isEmpty ? '1.0.0' : currentVersion}',
                  chevron: true,
                  showDivider: false,
                  onTap: () => context.push('/app-update'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/auth');
                },
                icon: const Icon(Icons.logout, color: AppColors.dangerRed),
                label: Text(
                  AppStrings.of(context, 'logout'),
                  style: TextStyle(color: AppColors.dangerRed),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Xóa tài khoản để nhỏ, ít nổi bật ở cuối màn.
            // 2 bước xác nhận; backend không có endpoint DELETE
            // /users/me nên chỉ xóa phiên đăng nhập trên thiết bị này
            // và ghi rõ cho người dùng.
            Center(
              child: TextButton(
                onPressed: () => _confirmDeleteAccount(context, ref),
                child: Text(
                  AppStrings.of(context, 'deleteAccount'),
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.dangerRed.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Đặt lại dữ liệu mẫu: xóa mọi dữ liệu người dùng đã tạo trên máy
  /// (key `tp_v1_*` + thư mục `user_media/`) rồi làm mới các provider
  /// đang hiển thị dữ liệu đó để app trở về trạng thái mẫu ban đầu.
  Future<void> _confirmResetDemoData() async {
    if (_resettingDemoData) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${AppStrings.of(context, 'resetDemoData')}?'),
        content: const Text(
          'Chuyến đi, bài viết và dữ liệu bạn đã tạo trên máy này sẽ bị '
          'xóa, app sẽ trở về trạng thái mẫu ban đầu. Hành động này '
          'không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.of(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            child: const Text('Đặt lại'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _resettingDemoData = true);
    try {
      await LocalDemoStore().resetAllDemoData();
      // Làm mới mọi provider hiển thị dữ liệu người dùng tạo trên máy.
      ref.invalidate(tripListProvider);
      ref.invalidate(walletProvider);
      ref.invalidate(feedProvider);
      ref.invalidate(momentsProvider);
      // Repository giữ danh mục/entry trong bộ nhớ nên cũng phải tạo
      // lại, nếu không danh mục đã đổi tên/xóa vẫn hiện sau khi reset.
      ref.invalidate(savedItemsRepositoryProvider);
      ref.invalidate(savedItemsProvider);
      ref.invalidate(savedPlacesProvider);
      ref.invalidate(profileProvider);
      ref.invalidate(notificationsProvider);
      ref.invalidate(chatProvider);
      ref.invalidate(myCheckinsProvider);
      ref.invalidate(passportProvider);
      ref.invalidate(travelBookProvider);
      ref.invalidate(placeReviewsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã đặt lại dữ liệu mẫu')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đặt lại dữ liệu mẫu thất bại. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _resettingDemoData = false);
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${AppStrings.of(context, 'deleteAccount')}?'),
        content: const Text(
          'Tài khoản và dữ liệu của bạn sẽ bị xóa khỏi thiết bị này. '
          'Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.of(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            child: Text(AppStrings.of(context, 'continueLabel')),
          ),
        ],
      ),
    );
    if (step1 != true || !context.mounted) return;
    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận lần cuối'),
        content: const Text(
          'Backend hiện chưa có endpoint xóa tài khoản trên server, '
          'nên thao tác này chỉ đăng xuất và xóa phiên đăng nhập trên '
          'thiết bị này. Bạn có chắc chắn muốn tiếp tục?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.of(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            child: const Text('Xóa trên thiết bị này'),
          ),
        ],
      ),
    );
    if (step2 != true || !context.mounted) return;
    await ref.read(authProvider.notifier).logout();
    if (context.mounted) {
      showTopAppToast(context, 'Đã xóa phiên đăng nhập trên thiết bị này.');
      context.go('/auth');
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary(context),
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(children: children),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.subtitleMaxLines = 1,
    this.trailingText,
    this.trailingWidget,
    this.chevron = false,
    this.showDivider = true,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;

  /// Số dòng tối đa của subtitle; null = xuống dòng không giới hạn
  /// (dùng cho mô tả dài như đặt lại dữ liệu mẫu).
  final int? subtitleMaxLines;
  final String? trailingText;
  final Widget? trailingWidget;
  final bool chevron;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 22, color: AppColors.textPrimary(context)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: subtitleMaxLines,
                          overflow: subtitleMaxLines == null
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailingWidget != null)
                  trailingWidget!
                else if (trailingText != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        trailingText!,
                        style: TextStyle(
                          fontSize: 14.5,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        chevron
                            ? Icons.chevron_right
                            : Icons.keyboard_arrow_down,
                        size: 20,
                        color: AppColors.muted,
                      ),
                    ],
                  )
                else if (chevron)
                  const Icon(
                    Icons.chevron_right,
                    size: 22,
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
        if (showDivider) Divider(height: 1, color: AppColors.border(context)),
      ],
    );
  }
}

class _ThemePill extends StatelessWidget {
  const _ThemePill({required this.themeMode, required this.onChanged});

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF0F0F3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pill(
            context,
            AppStrings.of(context, 'themeLight'),
            themeMode == ThemeMode.light,
            () => onChanged(ThemeMode.light),
          ),
          _pill(
            context,
            AppStrings.of(context, 'themeDark'),
            themeMode == ThemeMode.dark,
            () => onChanged(ThemeMode.dark),
          ),
        ],
      ),
    );
  }

  Widget _pill(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.cardBg(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: selected && !AppColors.isDark(context)
              ? AppColors.cardShadow
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.textPrimary(context)
                : AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}
