import 'package:flutter/material.dart';

import '../widgets/error_state.dart';
import 'theme/app_theme.dart';

/// Shown when Firebase or local storage fails to initialise at start-up, so
/// the user sees a friendly message and can retry instead of a blank screen.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: Scaffold(
        body: SafeArea(
          child: ErrorState(
            message:
                'The app could not start.\nPlease check your internet connection and try again.',
            onRetry: onRetry,
          ),
        ),
      ),
    );
  }
}
