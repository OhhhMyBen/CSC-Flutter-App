import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_banner.dart';

/// Shown to signed-in users whose account is inactive or banned. They cannot
/// reach any protected feature from here.
class AccountStatusScreen extends StatelessWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final banned = auth.status == AuthStatus.banned;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    banned ? Icons.block : Icons.pause_circle_outline,
                    size: 72,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  StatusBanner(
                    type: StatusBannerType.error,
                    title: banned ? 'Account banned' : 'Account inactive',
                    message: banned
                        ? 'Your account has been banned. You can no longer use CSC Reviewer. Contact the administrator if you believe this is a mistake.'
                        : 'Your account is currently inactive. Contact the administrator to have it reactivated.',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton.icon(
                    onPressed: auth.signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
