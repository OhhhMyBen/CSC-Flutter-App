import 'package:flutter/material.dart';

import '../../app/constants/app_constants.dart';
import '../../app/theme/app_spacing.dart';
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
            Icon(Icons.school_rounded, size: 88, color: theme.colorScheme.primary),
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
