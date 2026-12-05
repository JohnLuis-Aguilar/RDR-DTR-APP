import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/notifications/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_typography.dart';
import 'core/widgets/app_logo.dart';
import 'data/providers.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/no_profile_screen.dart';
import 'features/auth/setup_required_screen.dart';
import 'features/shell/admin_shell.dart';
import 'features/shell/employee_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.isConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
  }
  await NotificationService.instance.initialize();
  runApp(const ProviderScope(child: RdrDtrApp()));
}

class RdrDtrApp extends StatelessWidget {
  const RdrDtrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AppConfig.isConfigured) {
      return const SetupRequiredScreen();
    }
    final auth = ref.watch(authControllerProvider);
    switch (auth.status) {
      case AuthStatus.checking:
        return const _Splash();
      case AuthStatus.unauthenticated:
        return const LoginScreen();
      case AuthStatus.noProfile:
        return const NoProfileScreen();
      case AuthStatus.inactive:
        return const NoProfileScreen(
          icon: Icons.lock_outline,
          title: 'Account deactivated',
          message:
              'Your account has been deactivated. Please contact an '
              'administrator if you believe this is a mistake.',
        );
      case AuthStatus.authenticated:
        final profile = auth.profile!;
        return profile.isAdmin ? const AdminShell() : const EmployeeShell();
    }
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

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
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 96),
              const SizedBox(height: 18),
              Text(
                'RDR DTR',
                style: AppTypography.display(26, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Maritime Consultancy Services',
                style: AppTypography.caption(size: 12, color: Colors.white70),
              ),
              const SizedBox(height: 28),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
