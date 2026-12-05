import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Filter chip as seen in the real screenshots: white pill, grey text;
/// selected = pink bg + white text. Optional leading icon.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.accent : Colors.white;
    final fg = selected ? Colors.white : AppColors.body;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppColors.chipRadius),
      elevation: selected ? 0 : 1,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppColors.chipRadius),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal scrollable row of filter chips. Optional [leadingIcon] adds
/// an icon-only chip at the start (Feed, phone_01: paper-plane chip).
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.labels,
    this.icons,
    this.selectedIndex = 0,
    this.onSelected,
    this.leadingIcon,
    this.onLeadingTap,
  });
  final List<String> labels;
  final List<IconData>? icons;
  final int selectedIndex;
  final ValueChanged<int>? onSelected;
  final IconData? leadingIcon;
  final VoidCallback? onLeadingTap;

  @override
  Widget build(BuildContext context) {
    final hasLeading = leadingIcon != null;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: labels.length + (hasLeading ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (hasLeading && i == 0) {
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppColors.chipRadius),
              elevation: 1,
              shadowColor: Colors.black12,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppColors.chipRadius),
                onTap: onLeadingTap,
                child: Container(
                  height: 36,
                  width: 36,
                  alignment: Alignment.center,
                  child: Icon(leadingIcon, size: 18, color: AppColors.primary),
                ),
              ),
            );
          }
          final index = hasLeading ? i - 1 : i;
          return AppFilterChip(
            label: labels[index],
            icon: icons != null && index < icons!.length ? icons![index] : null,
            selected: index == selectedIndex,
            onTap: () => onSelected?.call(index),
          );
        },
      ),
    );
  }
}
