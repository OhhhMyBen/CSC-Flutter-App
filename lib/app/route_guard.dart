import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/auth/account_status_screen.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/loading_widget.dart';

/// Protects a route by authentication, account status and (optionally) role.
///
/// This is a UX guard only. Real authorization is enforced by Realtime
/// Database security rules; a student reaching an admin route by manipulation
/// still cannot read or write admin data.
class RouteGuard extends StatelessWidget {
  const RouteGuard({super.key, required this.child, this.requiredRole});

  final Widget child;
  final UserRole? requiredRole;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    switch (auth.status) {
      case AuthStatus.initializing:
        return const Scaffold(body: LoadingWidget());
      case AuthStatus.unauthenticated:
        return const _AccessDenied(message: 'Please sign in to continue.');
      case AuthStatus.inactive:
      case AuthStatus.banned:
        return const AccountStatusScreen();
      case AuthStatus.error:
        return _AccessDenied(message: auth.errorMessage ?? 'Something went wrong.');
      case AuthStatus.authenticated:
        if (requiredRole == UserRole.admin && !auth.isAdmin) {
          return const _AccessDenied(
            message: 'You do not have permission to open this page.',
          );
        }
        return child;
    }
  }
}

class _AccessDenied extends StatelessWidget {
  const _AccessDenied({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Access denied')),
      body: EmptyState(
        icon: Icons.lock_outline,
        message: message,
        action: FilledButton(
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
          child: const Text('Back to start'),
        ),
      ),
    );
  }
}
