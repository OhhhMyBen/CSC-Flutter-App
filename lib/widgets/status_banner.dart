import 'package:flutter/material.dart';

import '../app/theme/app_colors.dart';
import '../app/theme/app_spacing.dart';

enum StatusBannerType { info, success, warning, error }

/// Inline banner. Always shows an icon and text, so meaning is never conveyed
/// by colour alone.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.message,
    this.type = StatusBannerType.info,
    this.title,
  });

  final String message;
  final String? title;
  final StatusBannerType type;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color color, Color background) = switch (type) {
      StatusBannerType.info => (
          Icons.info_outline,
          scheme.onSecondaryContainer,
          scheme.secondaryContainer,
        ),
      StatusBannerType.success => (
          Icons.check_circle_outline,
          AppColors.correct(context),
          scheme.surfaceContainerHighest,
        ),
      StatusBannerType.warning => (
          Icons.warning_amber_rounded,
          AppColors.warning(context),
          scheme.surfaceContainerHighest,
        ),
      StatusBannerType.error => (
          Icons.error_outline,
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
    };

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(color: color),
                    ),
                  Text(
                    message,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
