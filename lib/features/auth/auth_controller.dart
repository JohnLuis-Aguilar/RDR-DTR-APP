import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/notifications/notification_service.dart';
import '../../data/models/profile.dart';
import '../../data/repositories/auth_repository.dart';

enum AuthStatus {
  checking,
  unauthenticated,
  authenticated,
  noProfile,
  inactive,
}

class AppAuthState {
  const AppAuthState({required this.status, this.profile, this.error});

  final AuthStatus status;
  final Profile? profile;
  final String? error;

  static const AppAuthState checking = AppAuthState(
    status: AuthStatus.checking,
  );
  static const AppAuthState unauthenticated = AppAuthState(
    status: AuthStatus.unauthenticated,
  );
}

class AuthController extends StateNotifier<AppAuthState> {
  AuthController(this._repository) : super(AppAuthState.checking) {
    _subscription = _repository.authStateChanges.listen(_onAuthChange);
    _bootstrap();
  }

  final AuthRepository _repository;
  StreamSubscription<AuthState>? _subscription;
  bool _loadingProfile = false;

  Future<void> _bootstrap() async {
    if (_repository.currentSession == null) {
      state = AppAuthState.unauthenticated;
      return;
    }
    await _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (_loadingProfile) return;
    _loadingProfile = true;
    try {
      final user = _repository.currentUser;
      if (user == null) {
        state = AppAuthState.unauthenticated;
        return;
      }
      final map = await _repository.fetchProfile(user.id);
      if (map == null) {
        state = const AppAuthState(status: AuthStatus.noProfile);
        return;
      }
      final profile = Profile.fromMap(map);
      state = AppAuthState(
        status: profile.isActive
            ? AuthStatus.authenticated
            : AuthStatus.inactive,
        profile: profile,
      );
    } catch (error) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        error: _friendly(error),
      );
    } finally {
      _loadingProfile = false;
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    state = const AppAuthState(status: AuthStatus.unauthenticated);
    try {
      await _repository.signIn(email: email, password: password);
      await _loadProfile();
    } catch (error) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        error: _friendly(error),
      );
    }
  }

  Future<void> signOut() async {
    await NotificationService.instance.cancelAll();
    await _repository.signOut();
    state = AppAuthState.unauthenticated;
  }

  Future<void> refreshProfile() => _loadProfile();

  void _onAuthChange(AuthState authState) {
    if (authState.event == AuthChangeEvent.signedOut) {
      state = AppAuthState.unauthenticated;
      return;
    }
    if (authState.session != null && state.status != AuthStatus.authenticated) {
      _loadProfile();
    }
  }

  String _friendly(Object error) {
    final message = error is AuthException ? error.message : error.toString();
    if (message.contains('Invalid login credentials')) {
      return 'Incorrect email or password.';
    }
    if (message.contains('Email not confirmed')) {
      return 'Please confirm your email address first.';
    }
    return message.replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
