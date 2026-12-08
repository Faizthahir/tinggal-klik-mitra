import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'status_chip.dart';

class KosCard extends StatelessWidget {
  const KosCard({
    super.key,
    required this.name,
    required this.address,
    required this.price,
    this.status,
    this.onTap,
  });

  final String name;
  final String address;
  final String price;
  final String? status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (status != null) ...[
                  StatusChip(label: status!, variant: StatusVariant.info),
                  const SizedBox(height: AppSpacing.s8),
                ],
                Text(name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s4),
                Text(address, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.s12),
                Text(price,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: AppColors.primary)),
              ],
            ),
          ),
        ),
      );
}
