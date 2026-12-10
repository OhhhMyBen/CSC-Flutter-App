import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/local_storage_service.dart';
import '../../../widgets/app_logo.dart';
import '../../admin/admin_dashboard_screen.dart';
import '../analytics/analytics_screen.dart';
import '../bookmarks/bookmarked_questions_screen.dart';
import '../exam/mock_exam_setup_screen.dart';
import '../practice/practice_setup_screen.dart';
import '../settings/settings_screen.dart';
import '../weak_topics/weak_topics_screen.dart';

/// Main Dashboard Screen for students and administrators.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isAdmin = user?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 28, borderRadius: 6),
            SizedBox(width: AppSpacing.sm),
            Text('CSC Reviewer'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Greeting & Profile Header
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Text(
                            user?.username.isNotEmpty == true
                                ? user!.username[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontSize: 24,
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
                                'Welcome, ${user?.firstName.isNotEmpty == true ? user!.firstName : (user?.username ?? 'Reviewer')}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? '',
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: AppSpacing.xs,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(
                                      isAdmin ? Icons.admin_panel_settings : Icons.school,
                                      size: 14,
                                    ),
                                    label: Text(
                                      (user?.role ?? UserRole.student).value.toUpperCase(),
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      (user?.status ?? AccountStatus.inactive).label,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Admin Banner (if Admin)
                if (isAdmin) ...[
                  Card(
                    color: Colors.purple.shade50,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: Colors.purple.shade200, width: 1.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.purple.shade100,
                        child: const Icon(Icons.admin_panel_settings, color: Colors.purple),
                      ),
                      title: const Text(
                        'Admin Control Portal',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple),
                      ),
                      subtitle: const Text('Manage questions, categories, users & registration keys'),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.purple),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                Text(
                  'Core Reviewer Features',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Core Feature Cards
                _FeatureCard(
                  title: 'Practice CSC Questions',
                  subtitle: 'Category selection, difficulty filters & instant explanations',
                  icon: Icons.assignment_outlined,
                  color: Colors.blue,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PracticeSetupScreen()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                _FeatureCard(
                  title: 'Timed Mock Examination',
                  subtitle: 'Simulate official Civil Service Exams under countdown timer',
                  icon: Icons.timer_outlined,
                  color: Colors.indigo,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MockExamSetupScreen()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                _FeatureCard(
                  title: 'Weak Topics & Spaced Repetition',
                  subtitle: 'Focus on high-error topics to achieve mastery',
                  icon: Icons.psychology_outlined,
                  color: Colors.deepOrange,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const WeakTopicsScreen()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                _FeatureCard(
                  title: 'Performance & CSC Readiness',
                  subtitle: 'View overall accuracy & estimated exam passing probability',
                  icon: Icons.analytics_outlined,
                  color: Colors.teal,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                const _BookmarkFeatureCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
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

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: ListTile(
        contentPadding: const EdgeInsets.all(AppSpacing.sm),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}

class _BookmarkFeatureCard extends StatefulWidget {
  const _BookmarkFeatureCard();

  @override
  State<_BookmarkFeatureCard> createState() => _BookmarkFeatureCardState();
}

class _BookmarkFeatureCardState extends State<_BookmarkFeatureCard> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _refreshCount();
  }

  void _refreshCount() {
    try {
      _count = LocalStorageService.instance.getBookmarkedQuestionIds().length;
    } catch (_) {
      _count = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = _count > 0
        ? '$_count saved question${_count == 1 ? '' : 's'} ready to review'
        : 'View and practice your saved questions';

    return _FeatureCard(
      title: 'Bookmarked Questions',
      subtitle: subtitle,
      icon: Icons.bookmarks_outlined,
      color: Colors.amber.shade800,
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const BookmarkedQuestionsScreen()),
        );
        if (mounted) {
          setState(_refreshCount);
        }
      },
    );
  }
}
