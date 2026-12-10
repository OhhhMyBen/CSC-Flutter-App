import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../widgets/app_logo.dart';
import '../../admin/admin_dashboard_screen.dart';
import '../analytics/analytics_screen.dart';
import '../bookmarks/bookmarked_questions_screen.dart';
import '../exam/mock_exam_setup_screen.dart';
import '../practice/practice_setup_screen.dart';
import '../settings/settings_screen.dart';
import '../weak_topics/weak_topics_screen.dart';

/// Main Dashboard Screen matching the Stitch Interactive Bento Grid design.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const List<String> _defaultTopics = [
    'General Information',
    'Numerical Ability',
    'Verbal Ability',
  ];

  bool _isMockMode = false;
  String? _selectedTopic; // null = All
  int _bookmarkCount = 0;
  int _weakTopicCount = 0;
  int _completedExamsCount = 0;
  double _readinessPercent = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboardStats();
  }

  Future<void> _loadDashboardStats() async {
    int bookmarks = 0;
    try {
      bookmarks = LocalStorageService.instance.getBookmarkedQuestionIds().length;
    } catch (_) {}

    if (mounted) {
      setState(() => _bookmarkCount = bookmarks);
    }

    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null || uid.isEmpty || uid == 'anonymous') return;

    try {
      final db = context.read<FirebaseDatabaseService>();
      final weakMap = await db.getMap(FirebasePaths.weakTopicsOf(uid));
      final resultsMap = await db.getMap(FirebasePaths.examResults);

      final userResults = <ExamResultModel>[];
      if (resultsMap != null) {
        resultsMap.forEach((id, val) {
          final r = ExamResultModel.fromMap(toStringMap(val), id: id);
          if (r.userId == uid) userResults.add(r);
        });
      }

      double readiness = 0;
      if (userResults.isNotEmpty) {
        int totalCorrect = 0;
        int totalQ = 0;
        for (final r in userResults) {
          totalCorrect += r.correctAnswers;
          totalQ += r.totalQuestions;
        }
        final overallAcc = totalQ > 0 ? (totalCorrect / totalQ) * 100.0 : 0.0;
        final mocks = userResults.where((r) => r.mode == ExamMode.mock).toList();
        double mockScore = overallAcc;
        if (mocks.isNotEmpty) {
          mockScore =
              mocks.fold(0.0, (sum, r) => sum + r.accuracy) / mocks.length;
        }
        readiness = ((mockScore * 0.6) + (overallAcc * 0.4)).clamp(0.0, 100.0);
      }

      if (!mounted) return;
      setState(() {
        _weakTopicCount = weakMap?.length ?? 0;
        _completedExamsCount = userResults.length;
        _readinessPercent = readiness;
      });
    } catch (_) {
      // Keep local/default metrics if offline
    }
  }

  Future<void> _navigateAndRefresh(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) {
      await _loadDashboardStats();
    }
  }

  String _shortTopicLabel(String topic) {
    if (topic == 'General Information') return 'General Info';
    if (topic == 'Numerical Ability') return 'Numerical';
    if (topic == 'Verbal Ability') return 'Verbal';
    return topic;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isAdmin = user?.isAdmin ?? false;
    final correctColor = AppColors.correct(context);
    final warningColor = AppColors.warning(context);

    List<String> topics = _defaultTopics;
    try {
      final loaded =
          context.watch<QuestionProvider>().allQuestionsByCategory.keys.toList();
      if (loaded.isNotEmpty) {
        loaded.sort();
        topics = loaded;
      }
    } catch (_) {}

    final firstName = user?.firstName.isNotEmpty == true
        ? user!.firstName
        : (user?.username.isNotEmpty == true ? user!.username : 'Reviewer');
    final initial = user?.username.isNotEmpty == true
        ? user!.username[0].toUpperCase()
        : firstName[0].toUpperCase();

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
            onPressed: () => _navigateAndRefresh(const SettingsScreen()),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboardStats,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Profile & Readiness Hero Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: scheme.primary,
                                  child: Text(
                                    initial,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Welcome, $firstName',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: AppSpacing.xs,
                                        children: [
                                          _StatusPill(
                                            label: (user?.role ??
                                                    UserRole.student)
                                                .value
                                                .toUpperCase(),
                                            background:
                                                scheme.secondaryContainer,
                                            foreground:
                                                scheme.onSecondaryContainer,
                                          ),
                                          _StatusPill(
                                            icon: Icons.check_circle,
                                            label: (user?.status ??
                                                    AccountStatus.inactive)
                                                .label,
                                            background: correctColor
                                                .withValues(alpha: 0.16),
                                            foreground: correctColor,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${_readinessPercent.round()}%',
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Readiness',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                minHeight: 8,
                                value: (_readinessPercent / 100.0)
                                    .clamp(0.0, 1.0),
                                backgroundColor: scheme.surfaceContainerHighest,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Admin Portal Banner (Admins only)
                    if (isAdmin) ...[
                      Card(
                        color: scheme.tertiaryContainer.withValues(alpha: 0.55),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: scheme.tertiaryContainer,
                            child: Icon(
                              Icons.admin_panel_settings,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                          title: Text(
                            'Admin Control Portal',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                          subtitle: const Text(
                            'Manage questions, categories, users & database',
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: scheme.onTertiaryContainer,
                          ),
                          onTap: () => _navigateAndRefresh(
                            const AdminDashboardScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Interactive Study Launcher
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Segmented Mode Switcher
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLow,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusMd),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _ModeTabButton(
                                    label: 'Practice',
                                    icon: Icons.assignment_outlined,
                                    selected: !_isMockMode,
                                    onTap: () =>
                                        setState(() => _isMockMode = false),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: _ModeTabButton(
                                    label: 'Mock Exam',
                                    icon: Icons.timer_outlined,
                                    selected: _isMockMode,
                                    onTap: () =>
                                        setState(() => _isMockMode = true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          // Topic Filter Chips
                          Text(
                            'Select topic',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              _TopicChip(
                                label: 'All',
                                selected: _selectedTopic == null,
                                onTap: () =>
                                    setState(() => _selectedTopic = null),
                              ),
                              ...topics.map(
                                (t) => _TopicChip(
                                  label: _shortTopicLabel(t),
                                  selected: _selectedTopic == t,
                                  onTap: () =>
                                      setState(() => _selectedTopic = t),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.sm),

                          // Live Summary + Count
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _isMockMode
                                      ? '50 questions · Timed simulation'
                                      : '20 questions · Instant explanations',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Text(
                                _isMockMode ? '50 Qs' : '20 Qs',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),

                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: Icon(
                              _isMockMode ? Icons.timer : Icons.play_arrow,
                            ),
                            label: Text(
                              _isMockMode
                                  ? 'Configure Mock Exam'
                                  : 'Start Practice Session',
                            ),
                            onPressed: () {
                              if (_isMockMode) {
                                _navigateAndRefresh(
                                  MockExamSetupScreen(
                                    initialCategory: _selectedTopic,
                                  ),
                                );
                              } else {
                                _navigateAndRefresh(
                                  PracticeSetupScreen(
                                    initialCategory: _selectedTopic,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 2x2 Interactive Bento Grid
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 1.2,
                      children: [
                        _BentoCard(
                          title: 'Weak Topics',
                          subtitle: 'Retest missed items',
                          metric: '$_weakTopicCount',
                          icon: Icons.psychology_outlined,
                          iconBg: scheme.tertiaryContainer,
                          iconFg: scheme.onTertiaryContainer,
                          onTap: () => _navigateAndRefresh(
                            const WeakTopicsScreen(),
                          ),
                        ),
                        _BentoCard(
                          title: 'Bookmarks',
                          subtitle: 'Saved for review',
                          metric: '$_bookmarkCount',
                          icon: Icons.bookmarks_outlined,
                          iconBg: warningColor.withValues(alpha: 0.16),
                          iconFg: warningColor,
                          onTap: () => _navigateAndRefresh(
                            const BookmarkedQuestionsScreen(),
                          ),
                        ),
                        _BentoCard(
                          title: 'Analytics',
                          subtitle: 'Completed exams',
                          metric: '$_completedExamsCount',
                          icon: Icons.analytics_outlined,
                          iconBg: correctColor.withValues(alpha: 0.16),
                          iconFg: correctColor,
                          onTap: () => _navigateAndRefresh(
                            const AnalyticsScreen(),
                          ),
                        ),
                        _BentoCard(
                          title: 'Full Simulation',
                          subtitle: '190-minute official',
                          metric: '170',
                          icon: Icons.timer_outlined,
                          iconBg: scheme.secondaryContainer,
                          iconFg: scheme.onSecondaryContainer,
                          onTap: () => _navigateAndRefresh(
                            const MockExamSetupScreen(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData? icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: scheme.secondaryContainer,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected ? scheme.onSecondaryContainer : scheme.onSurface,
      ),
      side: BorderSide(
        color: selected ? scheme.primary : scheme.outlineVariant,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _BentoCard extends StatelessWidget {
  const _BentoCard({
    required this.title,
    required this.subtitle,
    required this.metric,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String metric;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: iconBg,
                    child: Icon(icon, size: 20, color: iconFg),
                  ),
                  Text(
                    metric,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
