import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/leaderboard_model.dart';
import '../../../models/question_model.dart';
import '../../../models/streak_model.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/app_update_service.dart';
import '../../../services/bookmark_service.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../services/offline_sync_service.dart';
import '../../../services/ranking_service.dart';
import '../../../services/server_time_service.dart';
import '../../../services/streak_service.dart';
import '../../../widgets/app_logo.dart';
import '../../admin/admin_dashboard_screen.dart';
import '../analytics/analytics_screen.dart';
import '../bookmarks/bookmarked_questions_screen.dart';
import '../exam/mock_exam_setup_screen.dart';
import '../practice/practice_setup_screen.dart';
import '../ranking/rankings_screen.dart';
import '../settings/settings_screen.dart';
import '../weak_topics/weak_topics_screen.dart';

/// Main Dashboard Screen matching Stitch "Home Dashboard (New UI)".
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
  bool _readinessExpanded = false;
  String? _selectedTopic; // null = All
  int _bookmarkCount = 0;
  int _weakTopicCount = 0;
  int _completedExamsCount = 0;
  double _readinessPercent = 0;
  Map<String, double> _categoryAccuracy = {};
  ExamSessionModel? _savedSession;
  StreakModel _streak = const StreakModel();
  int _rankingQuestionCount = LeaderboardModel.questionLimit;
  AppUpdateInfo? _availableUpdate;
  bool _updateBannerDismissed = false;
  bool _forceDialogShown = false;

  @override
  void initState() {
    super.initState();
    _loadDashboardStats();
  }

  Future<void> _loadDashboardStats() async {
    int bookmarks = 0;
    try {
      bookmarks =
          LocalStorageService.instance.getBookmarkedQuestionIds().length;
    } catch (_) {}

    if (mounted) {
      setState(() => _bookmarkCount = bookmarks);
    }

    final uid = context.read<AuthProvider>().user?.id;
    final effectiveUid = (uid == null || uid.isEmpty) ? 'anonymous' : uid;
    final localStreak = StreakService.instance.loadLocal(effectiveUid);
    if (mounted) {
      setState(() => _streak = localStreak);
    }

    if (uid == null || uid.isEmpty || uid == 'anonymous') return;

    try {
      final saved = await LocalStorageService.instance.loadExamSession(uid);
      if (mounted) {
        setState(() => _savedSession = saved);
      }
    } catch (_) {}

    if (!mounted) return;

    try {
      final db = context.read<FirebaseDatabaseService>();
      final qProvider = context.read<QuestionProvider>();
      final synced = await OfflineSyncService.instance.syncPending(db: db);
      if (synced > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Synced $synced offline item(s) to cloud.'),
            backgroundColor: Colors.green,
          ),
        );
      }
      final streak = await StreakService.instance.loadStreak(uid, db: db);
      final rankingCount =
          await RankingService.instance.getMonthlyQuestionCount(db: db);
      final syncedBookmarks =
          await BookmarkService.instance.syncBookmarks(uid, db: db);
      final currentVer =
          await AppUpdateService.instance.getCurrentVersionInfo();
      final latestUpdate =
          await AppUpdateService.instance.fetchLatestUpdate(db: db);
      final hasUpdate = latestUpdate != null &&
          latestUpdate.isNewerThan(
            currentVersion: currentVer.version,
            currentBuildNumber: currentVer.buildNumber,
          );
      if (mounted) {
        setState(() {
          _streak = streak;
          _rankingQuestionCount = rankingCount;
          _bookmarkCount = syncedBookmarks.length;
          _availableUpdate = hasUpdate ? latestUpdate : null;
        });
        if (hasUpdate &&
            latestUpdate.forceUpdate &&
            !_forceDialogShown) {
          _forceDialogShown = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showForceUpdateDialog(latestUpdate);
          });
        }
      }
      if (qProvider.allQuestionsByCategory.isEmpty) {
        await qProvider.loadAllQuestions(activeOnly: false);
      }
      final questionById = <String, QuestionModel>{
        for (final q
            in qProvider.allQuestionsByCategory.values.expand((l) => l))
          q.id: q,
      };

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
      final catCorrect = <String, int>{};
      final catTotal = <String, int>{};

      if (userResults.isNotEmpty) {
        int totalCorrect = 0;
        int totalQ = 0;
        for (final r in userResults) {
          totalCorrect += r.correctAnswers;
          totalQ += r.totalQuestions;

          if (r.answers.isNotEmpty) {
            for (final entry in r.answers.entries) {
              final q = questionById[entry.key];
              if (q != null && q.category.isNotEmpty) {
                catTotal[q.category] = (catTotal[q.category] ?? 0) + 1;
                if (entry.value.correct) {
                  catCorrect[q.category] = (catCorrect[q.category] ?? 0) + 1;
                }
              }
            }
          }
        }
        final overallAcc = totalQ > 0 ? (totalCorrect / totalQ) * 100.0 : 0.0;
        final mocks =
            userResults.where((r) => r.mode == ExamMode.mock).toList();
        double mockScore = overallAcc;
        if (mocks.isNotEmpty) {
          mockScore =
              mocks.fold(0.0, (sum, r) => sum + r.accuracy) / mocks.length;
        }
        readiness = ((mockScore * 0.6) + (overallAcc * 0.4)).clamp(0.0, 100.0);
      }

      final catAcc = <String, double>{
        for (final cat in catTotal.keys)
          cat: (catTotal[cat] ?? 0) > 0
              ? ((catCorrect[cat] ?? 0) / catTotal[cat]!) * 100.0
              : 0.0,
      };

      if (!mounted) return;
      setState(() {
        _weakTopicCount = weakMap?.length ?? 0;
        _completedExamsCount = userResults.length;
        _readinessPercent = readiness;
        _categoryAccuracy = catAcc;
      });
    } catch (_) {
      // Keep local/default metrics if offline
    }
  }

  Future<void> _showForceUpdateDialog(AppUpdateInfo update) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.system_update, color: Colors.orange),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('Update Required')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Version v${update.latestVersion} (build ${update.buildNumber}) is required to continue using CSC Reviewer.',
              ),
              if (update.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  update.releaseNotes,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Download Update'),
              onPressed: () =>
                  AppUpdateService.instance.openDownloadUrl(update.downloadUrl),
            ),
          ],
        ),
      ),
    );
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
    if (topic == 'General Information') return 'General';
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
    final wrongColor = AppColors.wrong(context);

    List<String> topics = _defaultTopics;
    int totalQuestionCount = 0;
    bool usingCachedQuestions = false;
    try {
      final qp = context.watch<QuestionProvider>();
      usingCachedQuestions = qp.isUsingCachedData;
      final map = qp.allQuestionsByCategory;
      if (map.isNotEmpty) {
        topics = map.keys.toList()..sort();
        totalQuestionCount = map.values.fold(0, (sum, l) => sum + l.length);
      }
    } catch (_) {}

    final firstName = user?.firstName.isNotEmpty == true
        ? user!.firstName
        : (user?.username.isNotEmpty == true ? user!.username : 'Reviewer');
    final initial = user?.username.isNotEmpty == true
        ? user!.username[0].toUpperCase()
        : firstName[0].toUpperCase();

    final summaryLine = topics.take(3).map((t) {
      final pct = _categoryAccuracy[t];
      return '${_shortTopicLabel(t)} ${pct != null ? '${pct.round()}%' : '—'}';
    }).join(' · ');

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
            tooltip: 'Monthly Rankings',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => _navigateAndRefresh(const RankingsScreen()),
          ),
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
                    if (usingCachedQuestions) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: warningColor.withValues(alpha: 0.14),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                          border: Border.all(
                            color: warningColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off,
                                size: 16, color: warningColor),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                'Offline mode · Using cached questions',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_availableUpdate != null &&
                        !_updateBannerDismissed) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: correctColor.withValues(alpha: 0.14),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                          border: Border.all(
                            color: correctColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.system_update,
                                size: 18, color: correctColor),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                'Update v${_availableUpdate!.latestVersion} available',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => AppUpdateService.instance
                                  .openDownloadUrl(
                                      _availableUpdate!.downloadUrl),
                              child: const Text('Download'),
                            ),
                            if (!_availableUpdate!.forceUpdate)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.close, size: 16),
                                onPressed: () => setState(
                                    () => _updateBannerDismissed = true),
                              ),
                          ],
                        ),
                      ),
                    ],
                    // Profile & Readiness Hero Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: scheme.primary,
                                  child: Text(
                                    initial,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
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
                                            label:
                                                (user?.role ?? UserRole.student)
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
                                            background: correctColor.withValues(
                                                alpha: 0.16),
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
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    Text(
                                      'Target: 80%',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            // Progress bar with 80% passing target tick
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final tickLeft =
                                    (constraints.maxWidth * 0.8) - 1.5;
                                return Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        minHeight: 8,
                                        value: (_readinessPercent / 100.0)
                                            .clamp(0.0, 1.0),
                                        backgroundColor:
                                            scheme.surfaceContainerHighest,
                                      ),
                                    ),
                                    Positioned(
                                      left: tickLeft.clamp(
                                          0.0, constraints.maxWidth - 3),
                                      top: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 3,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            // Collapsible Readiness Breakdown
                            InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusSm),
                              onTap: () => setState(
                                () => _readinessExpanded = !_readinessExpanded,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusSm),
                                  border:
                                      Border.all(color: scheme.outlineVariant),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.bar_chart,
                                      size: 16,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        summaryLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                    Text(
                                      'Details',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    Icon(
                                      _readinessExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      size: 18,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_readinessExpanded) ...[
                              const SizedBox(height: AppSpacing.xs),
                              for (final t in topics) ...[
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        t,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Builder(
                                        builder: (_) {
                                          final acc = _categoryAccuracy[t];
                                          if (acc == null) {
                                            return Text(
                                              'No attempts yet',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            );
                                          }
                                          final isFocus = acc < 60;
                                          final label = isFocus
                                              ? '${acc.round()}% (Focus)'
                                              : '${acc.round()}%';
                                          return Text(
                                            label,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: isFocus
                                                  ? wrongColor
                                                  : correctColor,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            _DailyStreakStrip(streak: _streak),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Admin Portal Banner (Admins only)
                    if (isAdmin) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: correctColor.withValues(alpha: 0.14),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusLg),
                          border: Border.all(color: correctColor),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                correctColor.withValues(alpha: 0.2),
                            child: Icon(
                              Icons.admin_panel_settings,
                              color: correctColor,
                            ),
                          ),
                          title: const Text(
                            'Admin Control Portal',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text(
                            'Manage questions, categories, users & database',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _navigateAndRefresh(
                            const AdminDashboardScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    // Monthly Rankings Banner
                    Card(
                      child: InkWell(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                        onTap: () =>
                            _navigateAndRefresh(const RankingsScreen()),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.emoji_events,
                                  color: Colors.amber,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Monthly Rankings',
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Daily quiz · $_rankingQuestionCount Qs · Resets monthly',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Interactive Study Launcher
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLowest,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusLg),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                          Text(
                            'Select topic',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          GridView.count(
                            crossAxisCount: 4,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: AppSpacing.xs,
                            mainAxisSpacing: AppSpacing.xs,
                            childAspectRatio: 1.25,
                            children: [
                              _TopicTile(
                                title: 'All',
                                subtitle: totalQuestionCount > 0
                                    ? '$totalQuestionCount Qs'
                                    : 'All Qs',
                                selected: _selectedTopic == null,
                                onTap: () =>
                                    setState(() => _selectedTopic = null),
                              ),
                              ...topics.take(3).map((t) {
                                final acc = _categoryAccuracy[t];
                                final isFocus = acc != null && acc < 60;
                                final sub = acc == null
                                    ? '—'
                                    : isFocus
                                        ? '${acc.round()}% Focus'
                                        : '${acc.round()}%';
                                return _TopicTile(
                                  title: _shortTopicLabel(t),
                                  subtitle: sub,
                                  highlightWarning: isFocus,
                                  selected: _selectedTopic == t,
                                  onTap: () =>
                                      setState(() => _selectedTopic = t),
                                );
                              }),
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

                    // Resume Banner (if saved session exists)
                    if (_savedSession != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusLg),
                          onTap: () {
                            final isMock = _savedSession!.mode == ExamMode.mock;
                            _navigateAndRefresh(
                              isMock
                                  ? const MockExamSetupScreen()
                                  : const PracticeSetupScreen(),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.bolt, color: scheme.primary),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Resume: ${_savedSession!.category} — Q${_savedSession!.currentIndex + 1} of ${_savedSession!.total}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          minHeight: 4,
                                          value: _savedSession!.total > 0
                                              ? (_savedSession!.answers.length /
                                                      _savedSession!.total)
                                                  .clamp(0.0, 1.0)
                                              : 0.0,
                                          backgroundColor:
                                              scheme.surfaceContainerHighest,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Icon(
                                  Icons.chevron_right,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),

                    // 2x2 Interactive Bento Grid
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 1.05,
                      children: [
                        _BentoCard(
                          title: 'Weak Topics',
                          subtitle: 'Retest missed items',
                          metric: '$_weakTopicCount',
                          footerText: _weakTopicCount > 0
                              ? '$_weakTopicCount to review'
                              : 'All caught up',
                          footerIcon: _weakTopicCount > 0
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_outline,
                          footerColor:
                              _weakTopicCount > 0 ? warningColor : correctColor,
                          icon: Icons.psychology_outlined,
                          iconBg: correctColor.withValues(alpha: 0.16),
                          iconFg: correctColor,
                          onTap: () => _navigateAndRefresh(
                            const WeakTopicsScreen(),
                          ),
                        ),
                        _BentoCard(
                          title: 'Bookmarks',
                          subtitle: 'Saved for review',
                          metric: '$_bookmarkCount',
                          footerText: 'Review $_bookmarkCount flagged →',
                          icon: Icons.bookmarks_outlined,
                          iconBg: warningColor.withValues(alpha: 0.16),
                          iconFg: warningColor,
                          onTap: () => _navigateAndRefresh(
                            const BookmarkedQuestionsScreen(),
                          ),
                        ),
                        _BentoCard(
                          title: 'Analytics',
                          subtitle: 'Completed',
                          metric: '$_completedExamsCount',
                          footerText: 'View readiness details →',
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
                          footerText: 'Official CSC format →',
                          icon: Icons.timer_outlined,
                          iconBg: scheme.secondaryContainer,
                          iconFg: scheme.onSecondaryContainer,
                          onTap: () => _navigateAndRefresh(
                            const MockExamSetupScreen(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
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

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.highlightWarning = false,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool highlightWarning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subColor = selected
        ? scheme.onSecondaryContainer
        : (highlightWarning
            ? AppColors.warning(context)
            : scheme.onSurfaceVariant);
    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      selected ? scheme.onSecondaryContainer : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: subColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BentoCard extends StatelessWidget {
  const _BentoCard({
    required this.title,
    required this.subtitle,
    required this.metric,
    required this.footerText,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.onTap,
    this.footerIcon,
    this.footerColor,
  });

  final String title;
  final String subtitle;
  final String metric;
  final String footerText;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onTap;
  final IconData? footerIcon;
  final Color? footerColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fColor = footerColor ?? scheme.onSurfaceVariant;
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
                    radius: 18,
                    backgroundColor: iconBg,
                    child: Icon(icon, size: 18, color: iconFg),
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
              Container(
                padding: const EdgeInsets.only(top: 6),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    if (footerIcon != null) ...[
                      Icon(footerIcon, size: 14, color: fColor),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        footerText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: fColor,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyStreakStrip extends StatelessWidget {
  const _DailyStreakStrip({required this.streak});

  final StreakModel streak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = ServerTimeService.instance.nowUtc();
    final streakCount = streak.streakCountAt(now);
    final unlocked = streak.isUnlockedAt(now);
    final doneToday = streak.isCompletedToday(now);
    final progress = streak.unlockProgressAt(now);
    final remaining = StreakModel.daysToUnlock - progress;

    const flameColor = Colors.deepOrange;
    final activeBg = flameColor.withValues(alpha: 0.10);
    final activeBorder = flameColor.withValues(alpha: 0.35);

    final String title;
    final String subtitle;
    if (unlocked) {
      title = '$streakCount Day Streak';
      subtitle = doneToday
          ? 'Completed today · Best: ${streak.longestStreak}d'
          : 'Complete a quiz today to keep it alive!';
    } else {
      title = 'Daily Streak ($progress/${StreakModel.daysToUnlock} days)';
      if (progress == 0) {
        subtitle = 'Take a quiz 3 days in a row to unlock Day 1';
      } else if (doneToday) {
        subtitle =
            'Done today · $remaining more day${remaining == 1 ? '' : 's'} to unlock Day 1';
      } else {
        subtitle =
            '$remaining more day${remaining == 1 ? '' : 's'} to unlock Day 1';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: (unlocked || progress > 0)
            ? activeBg
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color:
              (unlocked || progress > 0) ? activeBorder : scheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(
            (unlocked || doneToday)
                ? Icons.local_fire_department
                : Icons.local_fire_department_outlined,
            color: (unlocked || progress > 0)
                ? flameColor
                : scheme.onSurfaceVariant,
            size: 24,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: (unlocked || progress > 0)
                        ? flameColor
                        : scheme.onSurface,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (unlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: doneToday
                    ? AppColors.correct(context).withValues(alpha: 0.16)
                    : flameColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                doneToday ? 'Active' : 'Play Today',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: doneToday ? AppColors.correct(context) : flameColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(StreakModel.daysToUnlock, (index) {
                final filled = index < progress;
                return Container(
                  width: 18,
                  height: 18,
                  margin: EdgeInsets.only(left: index == 0 ? 0 : 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? flameColor : scheme.surfaceContainerHighest,
                  ),
                  child: filled
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : Text(
                          '${index + 1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                );
              }),
            ),
        ],
      ),
    );
  }
}
