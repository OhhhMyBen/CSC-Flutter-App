import 'package:flutter/material.dart';

/// "Try again" button used by error states.
class RetryButton extends StatelessWidget {
  const RetryButton({super.key, required this.onPressed, this.label = 'Try again'});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.refresh),
      label: Text(label),
    );
  }
}
