import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_card.dart';

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color,
    this.hint,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.royal600;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          if (icon != null)
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: tint, size: 20),
            ),
          if (icon != null) const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label.toUpperCase(), style: AppTypography.label(size: 10)),
                const SizedBox(height: 3),
                Text(value, style: AppTypography.display(24)),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(hint!, style: AppTypography.caption(size: 11)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
