import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/status_chip.dart';

class LeaveStatusChip extends StatelessWidget {
  const LeaveStatusChip({
    super.key,
    required this.status,
    required this.label,
  });

  final String status;
  final String label;

  static Color colorFor(String status) {
    switch (status) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      case 'cancelled':
        return AppColors.muted;
      default:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StatusChip(label: label, color: colorFor(status));
  }
}
