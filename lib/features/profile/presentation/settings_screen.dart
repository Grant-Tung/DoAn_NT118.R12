import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../app_update/application/app_update_provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../budget/presentation/currency_converter_sheet.dart';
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
import '../../subscription/application/subscription_provider.dart';
import '../../travel_book/application/travel_book_provider.dart';
import '../../trip_detail/application/trip_provider.dart';

/// Màn hình Cài đặt riêng.
/// Ô thứ 4 chỉ hiện icon tia sáng + số 500 — KHÔNG gắn nhãn "AI Credits".
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _autoTranslate = true;
  bool _announcementDismissed = false;

  /// Đang đặt lại dữ liệu demo — khóa mục bấm để không reset chồng nhau.
  bool _resettingDemoData = false;

  /// chọn 1 trong 12 locale, hoặc để theo ngôn ngữ hệ thống.
  /// Chỉ đổi ngôn ngữ giao diện + chuỗi hệ thống (date picker...); các màn
  /// chi tiết vẫn dùng chuỗi tiếng Việt cứng và sẽ chuyển dần sang bảng
  /// `AppStrings`.
  Future<void> _showLanguagePicker(BuildContext context) async {
    final current = ref.read(localeProvider);
    // `chose` phân biệt "bấm chọn 1 mục" với "bấm ngoài dialog để đóng"
    // (cả hai đều khiến showDialog trả về, nhưng chỉ mục đầu mới đổi).
    var chose = false;
    Locale? chosen;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ngôn ngữ'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              RadioListTile<Locale?>(
                title: const Text('Theo hệ thống'),
                value: null,
                groupValue: current,
                onChanged: (v) {
                  chose = true;
                  chosen = v;
                  Navigator.of(ctx).pop();
                },
              ),
              ...AppStrings.supportedLocales.map(
                (locale) => RadioListTile<Locale?>(
                  title: Text(
                    AppStrings.localeNames[locale.languageCode] ??
                        locale.languageCode,
                  ),
                  value: locale,
                  groupValue: current,
                  onChanged: (v) {
                    chose = true;
                    chosen = v;
                    Navigator.of(ctx).pop();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chose && chosen != current && mounted) {
      await ref.read(localeProvider.notifier).setLocale(chosen);
    }
  }

  /// Sheet nhập mã giới thiệu thật: gọi cùng
  /// `profileProvider.applyReferralCode` như thẻ giới thiệu trên Profile.
  /// Sheet trả về mã đã nhập; controller thuộc về widget `_ReferralSheet`
  /// (dispose theo vòng đời route, tránh lỗi "used after being disposed"
  /// khi dispose ngay sau pop trong lúc animation thoát còn chạy).
  Future<void> _openReferralSheet() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => const _ReferralSheet(),
    );
    if (code == null || code.isEmpty || !mounted) return;
    final err = await ref
        .read(profileProvider.notifier)
        .applyReferralCode(code);
    if (!mounted) return;
    showTopAppToast(
      context,
      err == null ? 'Đã nhập mã giới thiệu' : 'Nhập mã thất bại: $err',
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final user = ref.watch(authProvider).user;
    final stars = user?.stars ?? 0;
    final credits = user?.aiCredits ?? 500;
    // thông báo hệ thống từ server (/public/configs).
    final announcement = ref.watch(appConfigProvider).config?.announcement;
    // trạng thái gói PRO (chỉ hiển thị, không tự đặt giá).
    final proLabel =
        ref.watch(subscriptionProvider).summary?.statusLabel ?? 'Miễn phí';
    // phiên bản app đang chạy (để hiển thị ở mục cập nhật).
    final currentVersion =
        ref.watch(appUpdateProvider).check?.currentVersion ?? '';
    // Mã mời của tôi: ưu tiên trạng thái giới thiệu, rồi hồ sơ, cuối
    // cùng là mã demo để mục Giới thiệu bạn bè luôn dùng được offline.
    final profileState = ref.watch(profileProvider);
    final referralStatus = profileState.referralStatus;
    final myReferralCode = (referralStatus?.myCode.trim().isNotEmpty ?? false)
        ? referralStatus!.myCode.trim()
        : (profileState.profile?.referralCode.trim().isNotEmpty ?? false)
        ? profileState.profile!.referralCode.trim()
        : 'TP-CONGTUNG';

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
          'Cài đặt',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
      ),
      body: SingleChildScrollView(
        // Đệm đáy chuẩn shell (104 + safe area) để nút Xóa tài khoản
        // cuộn lên trọn trên thanh điều hướng nổi, không bị pill đè chữ.
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // thông báo hệ thống từ server (nếu có), bấm × để ẩn.
            if (announcement != null &&
                announcement.trim().isNotEmpty &&
                !_announcementDismissed)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_outlined, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(announcement)),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () =>
                          setState(() => _announcementDismissed = true),
                    ),
                  ],
                ),
              ),
            // Hàng 4 ô trên cùng: Ví / Thông báo / ★0 / ✨500
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
                boxShadow: AppColors.isDark(context)
                    ? null
                    : AppColors.cardShadow,
              ),
              child: Row(
                children: [
                  _QuickTile(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Ví',
                    onTap: () => context.push('/wallet'),
                  ),
                  _QuickTile(
                    icon: Icons.notifications_outlined,
                    label: 'Thông báo',
                    onTap: () => context.push('/notifications'),
                  ),
                  _QuickTile(
                    icon: Icons.star,
                    label: '$stars',
                    isStar: true,
                    onTap: () => context.push('/stars'),
                  ),
                  _QuickTile(
                    icon: Icons.auto_awesome,
                    label: '$credits',
                    labelWidget: AnimatedNumber(
                      value: credits,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    onTap: () {
                      // flag aiTrip từ server — tắt thì không vào.
                      if (!ref
                          .read(appConfigProvider.notifier)
                          .isFeatureEnabled('aiTrip')) {
                        showTopAppToast(
                          context,
                          'Tính năng AI Trip hiện đang tắt theo cấu hình '
                          'server.',
                        );
                        return;
                      }
                      context.push('/ai-trip');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Giới thiệu bạn bè'),
            const SizedBox(height: 8),
            _ReferralInviteCard(
              code: myReferralCode,
              invitedCount: referralStatus?.invitedCount,
              onCopy: () async {
                await Clipboard.setData(ClipboardData(text: myReferralCode));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('Đã sao chép mã $myReferralCode')),
                  );
              },
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Tùy chọn'),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.translate,
                  label: 'Ngôn ngữ',
                  // hiện ngôn ngữ đang dùng; bấm để chọn 1 trong
                  // 12 locale (hoặc theo hệ thống).
                  trailingText:
                      AppStrings.localeNames[ref
                              .watch(localeProvider)
                              ?.languageCode ??
                          Localizations.localeOf(context).languageCode] ??
                      'Tiếng Việt',
                  onTap: () => _showLanguagePicker(context),
                ),
                _OptionRow(
                  icon: Icons.g_translate,
                  label: 'Tự động dịch bài viết',
                  trailingWidget: Switch(
                    value: _autoTranslate,
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.isDark(context)
                        ? AppColors.primary
                        : Colors.black,
                    onChanged: (v) => setState(() => _autoTranslate = v),
                  ),
                ),
                _OptionRow(
                  icon: Icons.currency_exchange_outlined,
                  label: 'Tiền tệ',
                  subtitle: 'Quy đổi nhanh theo tỷ giá tham khảo',
                  trailingText: 'VND',
                  chevron: true,
                  onTap: () => showCurrencyConverterSheet(context),
                ),
                _OptionRow(
                  icon: Icons.public,
                  label: 'Quốc gia của bạn',
                  trailingText: 'Việt Nam',
                  chevron: true,
                  onTap: () => showTopAppToast(context, 'Quốc gia: Việt Nam'),
                ),
                _OptionRow(
                  icon: Icons.card_giftcard_outlined,
                  label: 'Nhập mã giới thiệu',
                  subtitle: 'Bạn còn 3 ngày để nhập mã giới thiệu',
                  // Trước đây chỉ toast "Đã mở..." mà không mở gì.
                  // Mở sheet nhập mã thật, gọi cùng
                  // profileProvider.applyReferralCode như thẻ giới thiệu
                  // trên Profile.
                  onTap: () => _openReferralSheet(),
                ),
                _OptionRow(
                  icon: Icons.wb_sunny_outlined,
                  label: 'Giao diện',
                  trailingWidget: _ThemePill(
                    themeMode: themeMode,
                    onChanged: (m) =>
                        ref.read(themeProvider.notifier).setThemeMode(m),
                  ),
                ),
                _OptionRow(
                  icon: Icons.workspace_premium_outlined,
                  label: 'Gói PRO',
                  trailingText: proLabel,
                  chevron: true,
                  onTap: () => context.push('/subscription'),
                ),
                _OptionRow(
                  icon: Icons.tune,
                  label: 'Nâng cao',
                  chevron: true,
                  showDivider: false,
                  onTap: () => showTopAppToast(context, 'Cài đặt nâng cao'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Hoạt động của bạn'),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _ActivityRow(
                  icon: Icons.luggage_outlined,
                  label: 'Chuyến đi của tôi',
                  onTap: () => context.push('/trips'),
                ),
                // Hộ chiếu du lịch — 1 lối vào duy nhất trong Cài đặt.
                _ActivityRow(
                  icon: Icons.book_outlined,
                  label: 'Hộ chiếu du lịch',
                  onTap: () => context.push('/passport'),
                ),
                _ActivityRow(
                  icon: Icons.navigation_outlined,
                  label: 'Ghi hành trình (Tracker)',
                  onTap: () => context.push('/tracker'),
                ),
                _ActivityRow(
                  icon: Icons.celebration_outlined,
                  label: 'Sự kiện & gặp gỡ',
                  onTap: () => context.push('/events'),
                ),
                _ActivityRow(
                  icon: Icons.emoji_events_outlined,
                  label: 'Quest Truy Tìm',
                  onTap: () => context.push('/quests'),
                ),
                _ActivityRow(
                  icon: Icons.storefront_outlined,
                  label: 'Marketplace',
                  onTap: () => context.push('/marketplace'),
                ),
                _ActivityRow(
                  icon: Icons.receipt_long_outlined,
                  label: 'Đơn đặt của tôi',
                  onTap: () => context.push('/bookings'),
                ),
                _ActivityRow(
                  icon: Icons.add_location_alt_outlined,
                  label: 'Đóng góp địa điểm',
                  onTap: () => context.push('/contributions'),
                ),
                _ActivityRow(
                  icon: Icons.format_list_bulleted,
                  label: 'Đóng góp của tôi',
                  onTap: () => context.push('/contributions?tab=1'),
                ),
                _ActivityRow(
                  icon: Icons.share_location_outlined,
                  label: 'Chia sẻ vị trí',
                  onTap: () => context.push('/social-location'),
                ),
                _ActivityRow(
                  icon: Icons.storefront_outlined,
                  label: 'Trở thành đối tác',
                  onTap: () => context.push('/partner'),
                ),
                _ActivityRow(
                  icon: Icons.flag_outlined,
                  label: 'Báo cáo của tôi',
                  onTap: () => context.push('/my-reports'),
                ),
                _ActivityRow(
                  icon: Icons.system_update_outlined,
                  label: 'Kiểm tra cập nhật',
                  trailingText: currentVersion.isEmpty
                      ? null
                      : 'v$currentVersion',
                  onTap: () => context.push('/app-update'),
                ),
                _ActivityRow(
                  icon: Icons.mail_outlined,
                  label: 'Lời mời',
                  onTap: () => context.push('/trips/join'),
                ),
                _ActivityRow(
                  icon: Icons.hourglass_empty,
                  label: 'Yêu cầu',
                  showDivider: false,
                  onTap: () => context.push('/notifications'),
                ),
              ],
            ),
            // lối vào quản trị địa điểm — CHỈ hiện khi tài khoản là
            // admin demo (role == "admin"). User thường không thấy gì khác.
            if (user?.isAdmin == true) ...[
              const SizedBox(height: 22),
              const _SectionLabel('Quản trị'),
              const SizedBox(height: 8),
              _WhiteCard(
                children: [
                  _ActivityRow(
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'Quản trị địa điểm',
                    showDivider: false,
                    onTap: () => context.push('/admin/places'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            const _SectionLabel('Dữ liệu'),
            const SizedBox(height: 8),
            _WhiteCard(
              children: [
                _OptionRow(
                  icon: Icons.restart_alt,
                  label: 'Đặt lại dữ liệu demo',
                  subtitle:
                      'Xóa chuyến đi, bài viết và dữ liệu bạn đã tạo '
                      'trên máy này',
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
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/auth');
                },
                icon: const Icon(Icons.logout, color: AppColors.dangerRed),
                label: const Text(
                  'Đăng xuất',
                  style: TextStyle(color: AppColors.dangerRed),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Xóa tài khoản — 2 bước xác nhận. Backend KHÔNG có endpoint
            // DELETE /users/me nên chỉ xóa phiên đăng nhập trên thiết bị
            // này và ghi rõ cho người dùng.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmDeleteAccount(context, ref),
                icon: const Icon(
                  Icons.delete_forever_outlined,
                  color: AppColors.dangerRed,
                ),
                label: const Text(
                  'Xóa tài khoản',
                  style: TextStyle(color: AppColors.dangerRed),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Đặt lại dữ liệu demo: xóa mọi dữ liệu người dùng đã tạo trên máy
  /// (key `tp_v1_*` + thư mục `user_media/`) rồi làm mới các provider
  /// đang hiển thị dữ liệu đó để app trở về trạng thái mẫu ban đầu.
  Future<void> _confirmResetDemoData() async {
    if (_resettingDemoData) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đặt lại dữ liệu demo?'),
        content: const Text(
          'Chuyến đi, bài viết và dữ liệu bạn đã tạo trên máy này sẽ bị '
          'xóa, app sẽ trở về trạng thái mẫu ban đầu. Hành động này '
          'không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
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
      ).showSnackBar(const SnackBar(content: Text('Đã đặt lại dữ liệu demo')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đặt lại dữ liệu demo thất bại. Vui lòng thử lại.'),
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
        title: const Text('Xóa tài khoản?'),
        content: const Text(
          'Tài khoản và dữ liệu của bạn sẽ bị xóa khỏi thiết bị này. '
          'Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            child: const Text('Tiếp tục'),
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
            child: const Text('Hủy'),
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

/// Thẻ giới thiệu bạn bè: mã mời của tôi + nút sao chép.
///
/// Bố cục dọc (tiêu đề trên, hàng mã + nút dưới) để không tràn ở
/// chiều rộng 320px; mã dài được cắt ellipsis trong ô của nó.
class _ReferralInviteCard extends StatelessWidget {
  const _ReferralInviteCard({
    required this.code,
    required this.invitedCount,
    required this.onCopy,
  });

  final String code;

  /// Số người đã nhập mã của tôi; `null` khi chưa tải được trạng thái.
  final int? invitedCount;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primarySoftBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.group_add_outlined,
                  size: 24,
                  color: AppColors.primaryFilled,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mời bạn bè cùng đi',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      invitedCount == null
                          ? 'Chia sẻ mã mời của bạn với bạn bè'
                          : '$invitedCount người đã nhập mã của bạn',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoftBg(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: Text(
                    code,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: onCopy,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.content_copy_outlined, size: 18),
                label: const Text(
                  'Sao chép',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isStar = false,
    this.labelWidget,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isStar;
  final Widget? labelWidget;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: isStar
                    ? const Color(0xFFFEF3C7)
                    : (isDark
                          ? AppColors.darkSurface
                          : const Color(0xFFF5F5F9)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                size: 26,
                color: isStar
                    ? AppColors.starAmber
                    : AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            labelWidget ??
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary(context),
                  ),
                ),
          ],
        ),
      ),
    );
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
    this.trailingText,
    this.trailingWidget,
    this.chevron = false,
    this.showDivider = true,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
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
            'Sáng',
            themeMode == ThemeMode.light,
            () => onChanged(ThemeMode.light),
          ),
          _pill(
            context,
            'Tối',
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

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showDivider = true,
    this.trailingText,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool showDivider;
  final String? trailingText;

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
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                if (trailingText != null) ...[
                  Text(
                    trailingText!,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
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

/// Nội dung sheet nhập mã giới thiệu. Sở hữu TextEditingController của
/// riêng nó và dispose theo vòng đời widget (khi route sheet bị gỡ),
/// thay vì dispose ngay sau `await showModalBottomSheet` ở caller.
class _ReferralSheet extends StatefulWidget {
  const _ReferralSheet();

  @override
  State<_ReferralSheet> createState() => _ReferralSheetState();
}

class _ReferralSheetState extends State<_ReferralSheet> {
  final _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nhập mã giới thiệu',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Bạn còn 3 ngày để nhập mã giới thiệu.',
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Mã giới thiệu',
              hintText: 'VD: TP-CONGTUNG',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                final code = _codeCtrl.text.trim();
                if (code.isEmpty) return;
                Navigator.pop(context, code);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text('Áp dụng'),
            ),
          ),
        ],
      ),
    );
  }
}
