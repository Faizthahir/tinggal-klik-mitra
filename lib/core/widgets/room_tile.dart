import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum RoomState { occupied, empty }

class RoomTile extends StatelessWidget {
  const RoomTile(
      {super.key, required this.label, required this.state, this.onTap});

  final String label;
  final RoomState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final occupied = state == RoomState.occupied;
    final color = occupied ? AppColors.primary : AppColors.info;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: occupied ? AppColors.roomOccupiedBorder : AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(occupied ? Icons.bed : Icons.meeting_room_outlined,
                  size: 20, color: color),
              const SizedBox(height: AppSpacing.s8),
              Text(label,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpacing.s4),
              Text(occupied ? 'Terisi' : 'Kosong',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
