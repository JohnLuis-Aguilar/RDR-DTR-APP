import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/brand/rdr-logo.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _Monogram(size: size),
        ),
      ),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.navy900,
        border: Border.all(
          color: AppColors.royal500,
          width: size > 48 ? 2.5 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        'RDR',
        style: AppTypography.inter(
          size: size * 0.26,
          weight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.logoSize = 30,
    this.light = false,
    this.showCompany = true,
  });

  final double logoSize;
  final bool light;
  final bool showCompany;

  @override
  Widget build(BuildContext context) {
    final primary = light ? Colors.white : AppColors.ink;
    final secondary = light ? Colors.white70 : AppColors.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppLogo(size: logoSize),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'RDR DTR',
              style: AppTypography.strong(size: 15, color: primary),
            ),
            if (showCompany)
              Text(
                'Maritime Consultancy Services',
                style: AppTypography.caption(size: 10, color: secondary),
              ),
          ],
        ),
      ],
    );
  }
}
