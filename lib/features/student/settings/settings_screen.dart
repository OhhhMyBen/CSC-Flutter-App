import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/app_update_service.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/notification_service.dart';

/// Application settings screen showing user profile info, theme options, and logout.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // User Info Section
                Text(
                  'Account Information',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: theme.colorScheme.primaryContainer,
                              child: Text(
                                user?.username.isNotEmpty == true
                                    ? user!.username[0].toUpperCase()
                                    : 'U',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.fullName.isNotEmpty == true
                                        ? user!.fullName
                                        : (user?.username ?? 'Reviewer'),
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (user?.username.isNotEmpty == true)
                                    Text(
                                      '@${user!.username}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.hintColor,
                                      ),
                                    ),
                                  if (user?.email.isNotEmpty == true)
                                    Text(
                                      user!.email,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.hintColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                (user?.isAdmin ?? false)
                                    ? Icons.admin_panel_settings
                                    : Icons.school,
                                size: 16,
                              ),
                              label: Text(
                                (user?.role ?? UserRole.student)
                                    .value
                                    .toUpperCase(),
                              ),
                            ),
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                (user?.status ?? AccountStatus.inactive).label,
                              ),
                            ),
                          ],
                        ),
                        if (user != null &&
                            (user.profession.isNotEmpty ||
                                user.address.isNotEmpty ||
                                user.birthDate.isNotEmpty)) ...[
                          const Divider(height: AppSpacing.lg),
                          if (user.profession.isNotEmpty)
                            _InfoRow(
                              icon: Icons.work_outline,
                              label: 'Profession',
                              value: user.profession,
                            ),
                          if (user.birthDate.isNotEmpty)
                            _InfoRow(
                              icon: Icons.cake_outlined,
                              label: 'Birth Date',
                              value: user.birthDate,
                            ),
                          if (user.address.isNotEmpty)
                            _InfoRow(
                              icon: Icons.location_on_outlined,
                              label: 'Address',
                              value: user.address,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // App Theme Section
                Text(
                  'App Theme',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < AppThemeMode.values.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _ThemeOptionTile(
                          mode: AppThemeMode.values[i],
                          selected:
                              settings.appThemeMode == AppThemeMode.values[i],
                          onTap: () =>
                              settings.setAppThemeMode(AppThemeMode.values[i]),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Daily Streak & Quiz Reminder Card
                const _DailyReminderCard(),
                const SizedBox(height: AppSpacing.md),

                // App Updates Card
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.system_update_outlined),
                    title: const Text(
                      'Check for Updates',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Check Google Drive for a newer APK'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _checkForUpdates(context),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Logout Button
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log Out', style: TextStyle(fontSize: 16)),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    await auth.signOut();
                    nav.popUntil((route) => route.isFirst);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Future<void> _checkForUpdates(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    FirebaseDatabaseService? db;
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final current = await AppUpdateService.instance.getCurrentVersionInfo();
    final latest = await AppUpdateService.instance.fetchLatestUpdate(db: db);
    if (!context.mounted) return;

    if (latest == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'You are on v${current.version} (build ${current.buildNumber}). No updates published yet.',
          ),
        ),
      );
      return;
    }

    final hasUpdate = latest.isNewerThan(
      currentVersion: current.version,
      currentBuildNumber: current.buildNumber,
    );

    if (!hasUpdate) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'You are up to date (v${current.version}, build ${current.buildNumber}).',
          ),
          backgroundColor: Colors.green,
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.system_update, color: Colors.green),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Update Available')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'New version v${latest.latestVersion} (build ${latest.buildNumber}) is available.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Installed: v${current.version} (build ${current.buildNumber})',
              style: Theme.of(dialogCtx).textTheme.bodySmall,
            ),
            if (latest.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'What\'s new:',
                style: Theme.of(dialogCtx)
                    .textTheme
                    .labelLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(latest.releaseNotes),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Later'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Download Update'),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              final opened = await AppUpdateService.instance
                  .openDownloadUrl(latest.downloadUrl);
              if (!opened) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Could not open the download link.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _DailyReminderCard extends StatefulWidget {
  const _DailyReminderCard();

  @override
  State<_DailyReminderCard> createState() => _DailyReminderCardState();
}

class _DailyReminderCardState extends State<_DailyReminderCard> {
  late bool _enabled;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    _enabled = NotificationService.instance.isEnabled();
    _time = TimeOfDay(
      hour: NotificationService.instance.getReminderHour(),
      minute: NotificationService.instance.getReminderMinute(),
    );
  }

  Future<void> _toggle(bool value) async {
    setState(() => _enabled = value);
    await NotificationService.instance.setEnabled(value);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Daily reminder time (before midnight)',
    );
    if (picked == null || !mounted) return;
    setState(() => _time = picked);
    await NotificationService.instance.setReminderTime(
      picked.hour,
      picked.minute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final formatted = _time.format(context);
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text(
              'Daily Streak Reminder',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              _enabled
                  ? 'Reminds you daily at $formatted to protect your streak'
                  : 'Off — you may miss daily quizzes & streak',
            ),
            value: _enabled,
            onChanged: _toggle,
          ),
          if (_enabled) ...[
            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: const Icon(Icons.schedule),
              title: const Text('Reminder Time'),
              trailing: TextButton(
                onPressed: _pickTime,
                child: Text(formatted),
              ),
              onTap: _pickTime,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.hintColor),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '$label: ',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  Color _previewColor(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.system:
        return Colors.blueGrey;
      case AppThemeMode.light:
        return const Color(0xFFF5F7FA);
      case AppThemeMode.dark:
        return const Color(0xFF1F242D);
      case AppThemeMode.oled:
        return const Color(0xFF000000);
      case AppThemeMode.dim:
        return const Color(0xFF15202B);
      case AppThemeMode.sepia:
        return const Color(0xFFF4ECD8);
      case AppThemeMode.highContrast:
        return const Color(0xFF00E5FF);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: _previewColor(mode),
          shape: BoxShape.circle,
          border: Border.all(
            color: theme.colorScheme.outline,
            width: 1.5,
          ),
        ),
        child: mode == AppThemeMode.system
            ? const Icon(Icons.brightness_auto, size: 16, color: Colors.white)
            : null,
      ),
      title: Text(
        mode.label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      subtitle: Text(mode.description, style: const TextStyle(fontSize: 12)),
      trailing: selected
          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
          : const Icon(Icons.circle_outlined),
      onTap: onTap,
    );
  }
}
