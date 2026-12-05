import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_logo.dart';

class SetupRequiredScreen extends StatelessWidget {
  const SetupRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navy900, AppColors.navy700, AppColors.royal600],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    const AppLogo(size: 88),
                    const SizedBox(height: 16),
                    Text(
                      'RDR DTR',
                      style: AppTypography.display(26, color: Colors.white),
                    ),
                    const SizedBox(height: 24),
                    AppCard(
                      padding: const EdgeInsets.all(26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Connect Supabase', style: AppTypography.h2()),
                          const SizedBox(height: 8),
                          Text(
                            'Create an env.json file in the project root with your '
                            'Supabase URL and anon/publishable key, then run the app '
                            'with --dart-define-from-file=env.json.',
                            style: AppTypography.body(
                              size: 14,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.canvasSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: SelectableText(
                              '{\n'
                              '  "SUPABASE_URL": "https://YOUR_PROJECT.supabase.co",\n'
                              '  "SUPABASE_ANON_KEY": "YOUR_ANON_KEY"\n'
                              '}',
                              style: AppTypography.mono(size: 12),
                            ),
                          ),
                          const SizedBox(height: 16),
                          SelectableText(
                            'flutter run --dart-define-from-file=env.json',
                            style: AppTypography.mono(
                              size: 12,
                              color: AppColors.royal600,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Apply supabase/migrations/20261203000000_init.sql in '
                            'the Supabase SQL editor before signing in.',
                            style: AppTypography.caption(size: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
