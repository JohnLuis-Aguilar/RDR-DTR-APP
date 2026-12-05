import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon = Icons.circle,
  });

  final String label;
  final Color color;
  final IconData icon;

  static const StatusChip present = StatusChip(
    label: 'Present',
    color: AppColors.success,
  );
  static const StatusChip late = StatusChip(
    label: 'Late',
    color: AppColors.warning,
  );
  static const StatusChip open = StatusChip(
    label: 'Clocked in',
    color: AppColors.royal600,
  );
  static const StatusChip missing = StatusChip(
    label: 'Missing out',
    color: AppColors.danger,
  );
  static const StatusChip completed = StatusChip(
    label: 'Completed',
    color: AppColors.success,
  );
  static const StatusChip edited = StatusChip(
    label: 'Edited',
    color: AppColors.navy700,
  );
  static const StatusChip active = StatusChip(
    label: 'Active',
    color: AppColors.success,
  );
  static const StatusChip inactive = StatusChip(
    label: 'Inactive',
    color: AppColors.muted,
  );
  static const StatusChip admin = StatusChip(
    label: 'Admin',
    color: AppColors.navy700,
  );
  static const StatusChip employee = StatusChip(
    label: 'Employee',
    color: AppColors.royal600,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 7, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTypography.caption(
              size: 12,
              color: color,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
