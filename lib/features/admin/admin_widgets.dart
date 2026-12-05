import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/cutoff.dart';
import '../../data/models/profile.dart';

class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar({super.key, required this.profile, this.size = 38});

  final Profile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.navy900,
      child: Text(
        profile.initials,
        style: AppTypography.strong(size: size * 0.32, color: Colors.white),
      ),
    );
  }
}

class CutoffSelector extends StatelessWidget {
  const CutoffSelector({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final Cutoff value;
  final List<Cutoff> options;
  final ValueChanged<Cutoff> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        border: Border.all(color: AppColors.hairline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Cutoff>(
          value: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(10),
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.muted,
          ),
          style: AppTypography.body(size: 13, color: AppColors.ink),
          items: [
            for (final cutoff in options)
              DropdownMenuItem(value: cutoff, child: Text(cutoff.label)),
          ],
          onChanged: (cutoff) {
            if (cutoff != null) onChanged(cutoff);
          },
        ),
      ),
    );
  }
}

class AdminErrorView extends StatelessWidget {
  const AdminErrorView({
    super.key,
    required this.error,
    required this.onRetry,
    this.title = 'Could not load data',
  });

  final Object error;
  final VoidCallback onRetry;
  final String title;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 28,
                color: AppColors.danger,
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.h3(),
              ),
              const SizedBox(height: 6),
              Text(
                error.toString().replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center,
                style: AppTypography.body(size: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Center(
                child: SecondaryButton(
                  label: 'Try again',
                  icon: Icons.refresh,
                  expand: false,
                  onPressed: onRetry,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
