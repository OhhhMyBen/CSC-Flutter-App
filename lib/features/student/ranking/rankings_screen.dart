import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/leaderboard_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/ranking_service.dart';
import '../../../services/server_time_service.dart';
import '../../../widgets/skeleton_card.dart';
import 'ranked_exam_screen.dart';

/// Monthly Rankings & 30-second Ranked Challenge screen.
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key});

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  bool _loading = true;
  bool _starting = false;
  int _questionCount = LeaderboardModel.questionLimit;
  int _missedPenalty = LeaderboardModel.defaultMissedDayPenalty;
  List<LeaderboardModel> _entries = const [];
  LeaderboardModel? _myAttempt;
  late final String _monthKey;

  @override
  void initState() {
    super.initState();
    _monthKey = LeaderboardModel.currentMonthKey(
      ServerTimeService.instance.nowUtc(),
    );
    _loadRankings();
  }

  String _formatMonthLabel(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length != 2) return monthKey;
    final y = parts[0];
    final m = int.tryParse(parts[1]) ?? 1;
    final monthName =
        (m >= 1 && m <= 12) ? _monthNames[m - 1] : parts[1];
    return '$monthName $y';
  }

  Future<void> _loadRankings() async {
    setState(() => _loading = true);
    final uid = context.read<AuthProvider>().user?.id ?? 'anonymous';
    FirebaseDatabaseService? db;
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final penalty = await RankingService.instance.getMissedDayPenalty(db: db);
    final results = await Future.wait([
      RankingService.instance.fetchMonthlyRankings(
        _monthKey,
        missedDayPenalty: penalty,
        db: db,
      ),
      RankingService.instance.getUserAttempt(_monthKey, uid, db: db),
      RankingService.instance.getMonthlyQuestionCount(db: db),
    ]);

    if (!mounted) return;
    setState(() {
      _missedPenalty = penalty;
      _entries = results[0] as List<LeaderboardModel>;
      _myAttempt = results[1] as LeaderboardModel?;
      _questionCount = results[2] as int;
      _loading = false;
    });
  }

  Future<void> _startRankedChallenge() async {
    final trustedNow = ServerTimeService.instance.nowUtc();
    if (_starting || (_myAttempt?.isCompletedToday(trustedNow) ?? false)) return;
    setState(() => _starting = true);

    try {
      final qProvider = context.read<QuestionProvider>();
      if (qProvider.allQuestionsByCategory.isEmpty) {
        await qProvider.loadAllQuestions(activeOnly: true);
      }

      final allActive = qProvider.allQuestionsByCategory.values
          .expand((list) => list)
          .where((q) => q.isActive)
          .toList();

      if (!mounted) return;
      if (allActive.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No active questions available for the Ranked Challenge.'),
          ),
        );
        return;
      }

      allActive.shuffle(Random());
      final selected = allActive.take(_questionCount).toList();

      final completed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => RankedExamScreen(
            questions: selected,
            monthKey: _monthKey,
          ),
        ),
      );

      if (completed == true && mounted) {
        await _loadRankings();
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final uid = context.watch<AuthProvider>().user?.id ?? 'anonymous';
    final myRankIndex = _entries.indexWhere((e) => e.uid == uid);
    final myRank = myRankIndex >= 0 ? myRankIndex + 1 : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Rankings'),
        actions: [
          IconButton(
            tooltip: 'Refresh Rankings',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadRankings,
          ),
        ],
      ),
      body: _loading
          ? const SkeletonList(count: 5)
          : RefreshIndicator(
              onRefresh: _loadRankings,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Monthly Challenge Header Card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.emoji_events,
                                        color: Colors.amber,
                                        size: 28,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${_formatMonthLabel(_monthKey)} Rankings',
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              'Daily quiz accumulates monthly points · Resets monthly',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    _missedPenalty > 0
                                        ? '$_questionCount random questions/day · 30s per question · Miss a day: -$_missedPenalty pts/day.'
                                        : '$_questionCount random questions/day · 30s per question · No missed-day penalty.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  if (!(_myAttempt?.isCompletedToday(
                                        ServerTimeService.instance.nowUtc(),
                                      ) ??
                                      false))
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: _starting
                                            ? null
                                            : _startRankedChallenge,
                                        icon: _starting
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(Icons.play_arrow),
                                        label: Text(
                                          _starting
                                              ? 'Preparing Daily Quiz...'
                                              : 'Start Today\'s Daily Quiz',
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding:
                                          const EdgeInsets.all(AppSpacing.sm),
                                      decoration: BoxDecoration(
                                        color: AppColors.correct(context)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusSm,
                                        ),
                                        border: Border.all(
                                          color: AppColors.correct(context)
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.check_circle,
                                            color: AppColors.correct(context),
                                          ),
                                          const SizedBox(width: AppSpacing.sm),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  myRank != null
                                                      ? 'Your Rank: #$myRank · ${_myAttempt!.effectiveScoreAt(missedDayPenalty: _missedPenalty, now: ServerTimeService.instance.nowUtc())} pts'
                                                      : 'Done Today · ${_myAttempt!.effectiveScoreAt(missedDayPenalty: _missedPenalty, now: ServerTimeService.instance.nowUtc())} pts',
                                                  style: theme
                                                      .textTheme.labelLarge
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.correct(
                                                      context,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '${_myAttempt!.daysCompleted} day(s) played · ${_myAttempt!.correctCount}/${_myAttempt!.totalQuestions} correct (${_myAttempt!.accuracy.toStringAsFixed(1)}%) · Come back tomorrow!',
                                                  style: theme
                                                      .textTheme.bodySmall
                                                      ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          Text(
                            'Leaderboard',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),

                          if (_entries.isEmpty)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.leaderboard_outlined,
                                      size: 40,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'No ranked entries yet this month.',
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Be the first to set a score on the board!',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Card(
                              child: Column(
                                children: List.generate(_entries.length, (i) {
                                  final entry = _entries[i];
                                  final rank = i + 1;
                                  final isMe = entry.uid == uid;
                                  final badgeColor = rank == 1
                                      ? Colors.amber
                                      : (rank == 2
                                          ? Colors.blueGrey.shade300
                                          : (rank == 3
                                              ? Colors.brown.shade400
                                              : scheme.surfaceContainerHighest));
                                  final badgeFg = rank <= 3
                                      ? Colors.black87
                                      : scheme.onSurfaceVariant;

                                  return Column(
                                    children: [
                                      if (i > 0) const Divider(height: 1),
                                      ListTile(
                                        tileColor: isMe
                                            ? scheme.primaryContainer
                                                .withValues(alpha: 0.25)
                                            : null,
                                        leading: CircleAvatar(
                                          radius: 16,
                                          backgroundColor: badgeColor,
                                          child: Text(
                                            '$rank',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: badgeFg,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          isMe
                                              ? '${entry.displayName} (You)'
                                              : entry.displayName,
                                          style: TextStyle(
                                            fontWeight: isMe
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${entry.daysCompleted}d · ${entry.correctCount}/${entry.totalQuestions} (${entry.accuracy.toStringAsFixed(0)}%)${entry.missedDaysAt(ServerTimeService.instance.nowUtc()) > 0 && _missedPenalty > 0 ? ' · -${entry.missedDaysAt(ServerTimeService.instance.nowUtc()) * _missedPenalty} missed' : ''}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        trailing: Text(
                                          '${entry.effectiveScoreAt(missedDayPenalty: _missedPenalty, now: ServerTimeService.instance.nowUtc())} pts',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
