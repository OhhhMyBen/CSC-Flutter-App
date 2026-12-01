import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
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
