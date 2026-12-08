import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum StatusVariant { success, warning, error, info }

class StatusChip extends StatelessWidget {
  const StatusChip(
      {super.key, required this.label, required this.variant, this.icon});

  final String label;
  final StatusVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (foreground, background) = switch (variant) {
      StatusVariant.success => isDark
          ? (AppColors.darkSuccess, AppColors.darkSuccessBg)
          : (AppColors.success, AppColors.successBg),
      StatusVariant.warning => isDark
          ? (AppColors.darkWarning, AppColors.darkWarningBg)
          : (AppColors.warning, AppColors.warningBg),
      StatusVariant.error => isDark
          ? (AppColors.darkError, AppColors.darkErrorBg)
          : (AppColors.error, AppColors.errorBg),
      StatusVariant.info => isDark
          ? (AppColors.darkPrimary, AppColors.darkPrimaryContainer)
          : (AppColors.info, AppColors.infoBg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 4)
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: foreground),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}
