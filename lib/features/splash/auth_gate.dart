import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/error_state.dart';
import '../auth/account_status_screen.dart';
import '../auth/login/login_screen.dart';
import '../student/home/home_screen.dart';
import 'splash_screen.dart';

/// Root widget that maps authentication state to the correct screen.
///
/// Because navigation is state-driven, signing in, signing out, or an admin
/// changing the account status while the app is open all update the UI
/// automatically — no screen has to remember to navigate.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AuthStatus? _previous;

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthProvider, AuthStatus>((p) => p.status);

    if (_previous != status) {
      _previous = status;
      // Drop any screens pushed on top (register, dialogs, etc.) so the new
      // state is always visible.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }

    switch (status) {
      case AuthStatus.initializing:
        return const SplashScreen();
      case AuthStatus.unauthenticated:
        return const LoginScreen();
      case AuthStatus.authenticated:
        return const HomeScreen();
      case AuthStatus.inactive:
      case AuthStatus.banned:
        return const AccountStatusScreen();
      case AuthStatus.error:
        final auth = context.read<AuthProvider>();
        return Scaffold(
          body: SafeArea(
            child: ErrorState(
              message: auth.errorMessage ?? 'Something went wrong.',
              onRetry: auth.retry,
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextButton(
                onPressed: auth.signOut,
                child: const Text('Sign out'),
              ),
            ),
          ),
        );
    }
  }
}
