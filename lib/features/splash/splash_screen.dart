import 'package:flutter/material.dart';

import '../../app/constants/app_constants.dart';
import '../../app/theme/app_spacing.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/loading_widget.dart';

/// Shown while Firebase restores the session and the profile loads.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppLogo(size: 96, borderRadius: 20),
            const SizedBox(height: AppSpacing.md),
            Text(AppConstants.appName, style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              height: AppSpacing.xxl,
              child: LoadingWidget(),
            ),
          ],
        ),
      ),
    );
  }
}
