import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_spacing.dart';
import '../../models/leaderboard_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/question_provider.dart';
import '../../services/app_update_service.dart';
import '../../services/firebase_database_service.dart';
import '../../services/ranking_service.dart';
import 'categories/category_management_screen.dart';
import 'codes/code_management_screen.dart';
import 'database/database_manager_screen.dart';
import 'questions/question_import_screen.dart';
import 'questions/question_list_screen.dart';
import 'reports/report_management_screen.dart';
import 'users/user_management_screen.dart';

/// Central Admin Portal Dashboard providing grid navigation to all administrative tools.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final adminTools = [
      _AdminToolItem(
        title: 'Question Bank',
        subtitle: 'Create, edit, search & filter CSC exam questions',
        icon: Icons.quiz_outlined,
        color: Colors.blue,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const QuestionListScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'Category Manager',
        subtitle: 'Manage subject categories & topics',
        icon: Icons.category_outlined,
        color: Colors.teal,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CategoryManagementScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'JSON Question Import',
        subtitle: 'Bulk import questions & categories from JSON',
        icon: Icons.file_upload_outlined,
        color: Colors.indigo,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const QuestionImportScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'User Management',
        subtitle: 'Monitor, activate, deactivate, or ban accounts',
        icon: Icons.manage_accounts_outlined,
        color: Colors.purple,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const UserManagementScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'Registration Codes',
        subtitle: 'Generate unique activation keys for new users',
        icon: Icons.vpn_key_outlined,
        color: Colors.orange,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CodeManagementScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'Reported Questions',
        subtitle: 'Review & resolve question issue reports from students',
        icon: Icons.report_problem_outlined,
        color: Colors.red,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ReportManagementScreen()),
        ),
      ),
      _AdminToolItem(
        title: 'Monthly Ranking Settings',
        subtitle: 'Set daily quiz items, missed-day penalty & force reset',
        icon: Icons.emoji_events_outlined,
        color: Colors.amber.shade700,
        onTap: () => _showMonthlyRankingSettingsDialog(context),
      ),
      _AdminToolItem(
        title: 'App Update',
        subtitle: 'Publish latest version & Google Drive APK link',
        icon: Icons.system_update_outlined,
        color: Colors.green,
        onTap: () => _showAppUpdateDialog(context),
      ),
      _AdminToolItem(
        title: 'Database File Manager',
        subtitle: 'Browse, edit & clear history or database records',
        icon: Icons.folder_copy_outlined,
        color: Colors.brown,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DatabaseManagerScreen()),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Management Portal'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Administrator Overview',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Full control over application content, users, keys, and questions.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                ),
                const SizedBox(height: AppSpacing.lg),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 600;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isWide ? 3 : 2,
                        crossAxisSpacing: AppSpacing.md,
                        mainAxisSpacing: AppSpacing.md,
                        childAspectRatio: 1.1,
                      ),
                      itemCount: adminTools.length,
                      itemBuilder: (context, index) {
                        final tool = adminTools[index];
                        return Card(
                          elevation: 2,
                          child: InkWell(
                            onTap: tool.onTap,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: tool.color.withValues(alpha: 0.15),
                                    child: Icon(tool.icon, color: tool.color, size: 28),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    tool.title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tool.subtitle,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Future<void> _showAppUpdateDialog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    FirebaseDatabaseService? db;
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final current = await AppUpdateService.instance.getCurrentVersionInfo();
    final existing = await AppUpdateService.instance.fetchLatestUpdate(db: db);
    if (!context.mounted) return;

    final versionCtrl = TextEditingController(
      text: existing?.latestVersion.isNotEmpty == true
          ? existing!.latestVersion
          : current.version,
    );
    final buildCtrl = TextEditingController(
      text: (existing?.buildNumber ?? current.buildNumber).toString(),
    );
    final urlCtrl = TextEditingController(text: existing?.downloadUrl ?? '');
    final notesCtrl = TextEditingController(text: existing?.releaseNotes ?? '');
    String? errorText;
    bool saving = false;
    bool forceUpdate = existing?.forceUpdate ?? false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setStateDialog) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.system_update, color: Colors.green),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('App Update Settings')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Installed version: v${current.version} (build ${current.buildNumber})',
                  style: Theme.of(dialogCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: versionCtrl,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Latest version (e.g. 1.1.0)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: buildCtrl,
                  enabled: !saving,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Build number (e.g. 2)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: urlCtrl,
                  enabled: !saving,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Google Drive APK link',
                    hintText: 'https://drive.google.com/...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: notesCtrl,
                  enabled: !saving,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Release notes (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Force Update'),
                  subtitle: const Text(
                    'Require users to download this version before continuing',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: forceUpdate,
                  onChanged: saving
                      ? null
                      : (v) => setStateDialog(() => forceUpdate = v),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    errorText!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final ver = versionCtrl.text.trim();
                      final build = int.tryParse(buildCtrl.text.trim()) ?? 0;
                      final url = urlCtrl.text.trim();
                      final notes = notesCtrl.text.trim();

                      if (ver.isEmpty) {
                        setStateDialog(() => errorText = 'Version is required.');
                        return;
                      }
                      if (build < 1) {
                        setStateDialog(
                          () => errorText = 'Build number must be at least 1.',
                        );
                        return;
                      }
                      final info = AppUpdateInfo(
                        latestVersion: ver,
                        buildNumber: build,
                        downloadUrl: url,
                        releaseNotes: notes,
                        forceUpdate: forceUpdate,
                      );
                      if (!info.hasValidUrl) {
                        setStateDialog(
                          () => errorText = 'Enter a valid http(s) download URL.',
                        );
                        return;
                      }
                      if (db == null) {
                        setStateDialog(
                          () => errorText = 'Database service unavailable.',
                        );
                        return;
                      }

                      setStateDialog(() {
                        saving = true;
                        errorText = null;
                      });
                      try {
                        await AppUpdateService.instance.saveUpdateInfo(
                          info,
                          db: db,
                        );
                        if (dialogCtx.mounted) {
                          Navigator.of(dialogCtx).pop();
                        }
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Published update v$ver (build $build).',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          errorText = 'Failed to save update info: $e';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    versionCtrl.dispose();
    buildCtrl.dispose();
    urlCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showMonthlyRankingSettingsDialog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    FirebaseDatabaseService? db;
    QuestionProvider? qProvider;
    String? currentUid;
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}
    try {
      qProvider = context.read<QuestionProvider>();
    } catch (_) {}
    try {
      currentUid = context.read<AuthProvider>().user?.id;
    } catch (_) {}

    final currentCount =
        await RankingService.instance.getMonthlyQuestionCount(db: db);
    final currentPenalty =
        await RankingService.instance.getMissedDayPenalty(db: db);
    if (qProvider != null && qProvider.allQuestionsByCategory.isEmpty) {
      try {
        await qProvider.loadAllQuestions(activeOnly: true);
      } catch (_) {}
    }
    final maxAvailable = qProvider == null
        ? 0
        : qProvider.allQuestionsByCategory.values
            .expand((l) => l)
            .where((q) => q.isActive)
            .length;

    if (!context.mounted) return;

    final countController = TextEditingController(text: currentCount.toString());
    final penaltyController =
        TextEditingController(text: currentPenalty.toString());
    final countPresets = [10, 20, 30, 40, 50];
    final penaltyPresets = [0, 50, 100, 200, 500];
    String? errorText;
    String? penaltyErrorText;
    bool saving = false;
    final monthKey = LeaderboardModel.currentMonthKey();

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setStateDialog) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.emoji_events, color: Colors.amber),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('Daily Quiz & Ranking')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  maxAvailable > 0
                      ? 'Daily quiz items (max available: $maxAvailable):'
                      : 'Daily quiz items:',
                  style: Theme.of(dialogCtx).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: countPresets.map((preset) {
                    final disabled = maxAvailable > 0 && preset > maxAvailable;
                    final selected = countController.text.trim() == '$preset';
                    return ChoiceChip(
                      label: Text('$preset'),
                      selected: selected,
                      onSelected: disabled || saving
                          ? null
                          : (_) {
                              setStateDialog(() {
                                countController.text = '$preset';
                                errorText = null;
                              });
                            },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: countController,
                  enabled: !saving,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Number of questions per day',
                    border: const OutlineInputBorder(),
                    errorText: errorText,
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setStateDialog(() => errorText = null);
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Missed-day penalty (points deducted per missed day):',
                  style: Theme.of(dialogCtx).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: penaltyPresets.map((preset) {
                    final selected = penaltyController.text.trim() == '$preset';
                    return ChoiceChip(
                      label: Text(preset == 0 ? 'None' : '-$preset'),
                      selected: selected,
                      onSelected: saving
                          ? null
                          : (_) {
                              setStateDialog(() {
                                penaltyController.text = '$preset';
                                penaltyErrorText = null;
                              });
                            },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: penaltyController,
                  enabled: !saving,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Penalty points per missed day',
                    border: const OutlineInputBorder(),
                    errorText: penaltyErrorText,
                  ),
                  onChanged: (_) {
                    if (penaltyErrorText != null) {
                      setStateDialog(() => penaltyErrorText = null);
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Testing Utility',
                  style: Theme.of(dialogCtx).textTheme.labelLarge?.copyWith(
                        color: Colors.red,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    icon: const Icon(Icons.restart_alt),
                    label: Text('Force Reset ($monthKey)'),
                    onPressed: saving
                        ? null
                        : () async {
                            final confirm = await showDialog<bool>(
                              context: dialogCtx,
                              builder: (confirmCtx) => AlertDialog(
                                title: const Text('Force Reset Monthly Ranking?'),
                                content: Text(
                                  'This will permanently clear all scores in "$monthKey" for testing. This cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(confirmCtx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.red,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(confirmCtx).pop(true),
                                    child: const Text('Reset Now'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm != true) return;
                            setStateDialog(() => saving = true);
                            try {
                              await RankingService.instance
                                  .forceResetMonthlyRankings(
                                monthKey,
                                currentUid: currentUid,
                                db: db,
                              );
                              if (dialogCtx.mounted) {
                                Navigator.of(dialogCtx).pop();
                              }
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Monthly rankings for $monthKey have been reset.',
                                  ),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            } catch (e) {
                              setStateDialog(() {
                                saving = false;
                                errorText = 'Failed to reset: $e';
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final parsedCount =
                          int.tryParse(countController.text.trim());
                      final parsedPenalty =
                          int.tryParse(penaltyController.text.trim());
                      if (parsedCount == null || parsedCount < 1) {
                        setStateDialog(
                          () => errorText = 'Enter a number of at least 1.',
                        );
                        return;
                      }
                      if (maxAvailable > 0 && parsedCount > maxAvailable) {
                        setStateDialog(
                          () => errorText =
                              'Cannot exceed $maxAvailable available questions.',
                        );
                        return;
                      }
                      if (parsedPenalty == null || parsedPenalty < 0) {
                        setStateDialog(
                          () => penaltyErrorText = 'Enter 0 or higher.',
                        );
                        return;
                      }

                      setStateDialog(() => saving = true);
                      try {
                        await RankingService.instance.saveRankingSettings(
                          questionCount: parsedCount,
                          missedDayPenalty: parsedPenalty,
                          db: db,
                        );
                        if (dialogCtx.mounted) {
                          Navigator.of(dialogCtx).pop();
                        }
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Saved: $parsedCount Qs/day · -$parsedPenalty pts/missed day.',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          errorText = 'Failed to save: $e';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    countController.dispose();
    penaltyController.dispose();
  }
}

class _AdminToolItem {
  const _AdminToolItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}
