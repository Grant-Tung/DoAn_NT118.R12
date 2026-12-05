import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock/mock_data.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_provider.dart';
import '../../shared/widgets/toast.dart';

/// Màn hình Cài đặt riêng (phone_12, spec §14.8).
/// Ô thứ 4 chỉ hiện icon tia sáng + số 500 — KHÔNG ghi nhãn "AI Credits".
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const List<IconData> _optionIcons = [
    Icons.translate, // Ngôn ngữ
    Icons.translate, // Tự động dịch bài viết
    Icons.currency_exchange_outlined, // Tiền tệ
    Icons.public, // Quốc gia của bạn
    Icons.card_giftcard_outlined, // Nhập mã giới thiệu
    Icons.wb_sunny_outlined, // Giao diện
    Icons.tune, // Nâng cao
  ];

  static const List<IconData> _activityIcons = [
    Icons.add_location_alt_outlined, // Đóng góp địa điểm
    Icons.format_list_bulleted, // Đóng góp của tôi
    Icons.mail_outlined, // Lời mời
    Icons.hourglass_empty, // Yêu cầu
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      backgroundColor: AppColors.settingsBg,
      appBar: AppBar(
        backgroundColor: AppColors.settingsBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.ink),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Cài đặt',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thẻ trắng trên cùng: 4 cột từ MockData.settingsQuick.
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                children: MockData.settingsQuick.map((quick) {
                  final IconData icon = quick.$1;
                  final String label = quick.$2;
                  final bool isStar = icon == Icons.star;
                  return Expanded(
                    child: GestureDetector(
                      // Ô "Thông báo" mở màn hình Thông báo (phone_26);
                      // các ô còn lại chỉ là mock.
                      onTap: () => label == 'Thông báo'
                          ? context.go('/notifications')
                          : showAddedToast(
                              context,
                              message: '$label (mock)',
                            ),
                      child: Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: isStar
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFF5F5F9),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              icon,
                              size: 26,
                              color: isStar
                                  ? AppColors.starAmber
                                  : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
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
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),
            const _SectionLabel('Tùy chọn'),
            const SizedBox(height: 8),
            // Thẻ "Tùy chọn" từ MockData.settingsOptions.
            _WhiteCard(
              children: [
                for (int i = 0; i < MockData.settingsOptions.length; i++)
                  _OptionRow(
                    icon: _optionIcons[i],
                    label: MockData.settingsOptions[i].$1,
                    trailing: MockData.settingsOptions[i].$2,
                    subtitle: MockData.settingsOptions[i].$3,
                    showDivider: i < MockData.settingsOptions.length - 1,
                    themeMode: themeMode,
                    onThemeChanged: (mode) =>
                        ref.read(themeModeProvider.notifier).state = mode,
                    onTap: () => showAddedToast(
                      context,
                      message: '${MockData.settingsOptions[i].$1} (mock)',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionLabel('Hoạt động của bạn'),
            const SizedBox(height: 8),
            // Thẻ "Hoạt động của bạn" từ MockData.settingsActivity.
            _WhiteCard(
              children: [
                for (int i = 0; i < MockData.settingsActivity.length; i++)
                  _ActivityRow(
                    icon: _activityIcons[i],
                    label: MockData.settingsActivity[i],
                    showDivider: i < MockData.settingsActivity.length - 1,
                    onTap: () => showAddedToast(
                      context,
                      message: '${MockData.settingsActivity[i]} (mock)',
                    ),
                  ),
              ],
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
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.grey,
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(children: children),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    required this.trailing,
    required this.subtitle,
    required this.showDivider,
    required this.themeMode,
    required this.onThemeChanged,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? trailing;
  final String? subtitle;
  final bool showDivider;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isToggle = trailing == 'toggle';
    final bool isTheme = trailing == 'theme';

    return Column(
      children: [
        InkWell(
          onTap: isToggle ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 22, color: AppColors.ink),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ink,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isToggle)
                  const _AutoTranslateSwitch()
                else if (isTheme)
                  _ThemePill(
                    themeMode: themeMode,
                    onChanged: onThemeChanged,
                  )
                else if (trailing == 'chevron')
                  const Icon(
                    Icons.chevron_right,
                    size: 22,
                    color: AppColors.muted,
                  )
                else if (trailing != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        trailing!,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.grey,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        label == 'Quốc gia của bạn'
                            ? Icons.chevron_right
                            : Icons.keyboard_arrow_down,
                        size: 20,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(height: 1, color: Color(0xFFF0F0F3)),
      ],
    );
  }
}

/// Toggle đen "Tự động dịch bài viết" — bật sẵn như ảnh thật.
class _AutoTranslateSwitch extends StatefulWidget {
  const _AutoTranslateSwitch();

  @override
  State<_AutoTranslateSwitch> createState() => _AutoTranslateSwitchState();
}

class _AutoTranslateSwitchState extends State<_AutoTranslateSwitch> {
  bool _on = true;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: _on,
      activeColor: Colors.black,
      activeTrackColor: Colors.black,
      inactiveThumbColor: Colors.white,
      onChanged: (value) => setState(() => _on = value),
    );
  }
}

/// Pill Sáng/Tối nối vào themeModeProvider.
class _ThemePill extends StatelessWidget {
  const _ThemePill({required this.themeMode, required this.onChanged});
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ThemePillButton(
            label: 'Sáng',
            selected: themeMode == ThemeMode.light,
            onTap: () => onChanged(ThemeMode.light),
          ),
          _ThemePillButton(
            label: 'Tối',
            selected: themeMode == ThemeMode.dark,
            onTap: () => onChanged(ThemeMode.dark),
          ),
        ],
      ),
    );
  }
}

class _ThemePillButton extends StatelessWidget {
  const _ThemePillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: selected ? AppColors.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected ? AppColors.ink : AppColors.grey,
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
    required this.showDivider,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool showDivider;
  final VoidCallback onTap;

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
                Icon(icon, size: 22, color: AppColors.ink),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(height: 1, color: Color(0xFFF0F0F3)),
      ],
    );
  }
}
