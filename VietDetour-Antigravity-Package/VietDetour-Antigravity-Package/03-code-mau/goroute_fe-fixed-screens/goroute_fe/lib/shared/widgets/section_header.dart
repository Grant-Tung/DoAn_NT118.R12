import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Section header: bold title + optional trailing arrow (phone_09 / 10).
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onTap, this.showArrow = true});
  final String title;
  final VoidCallback? onTap;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
          if (showArrow)
            GestureDetector(
              onTap: onTap,
              child: const Icon(Icons.arrow_forward, size: 20, color: AppColors.grey),
            ),
        ],
      ),
    );
  }
}
