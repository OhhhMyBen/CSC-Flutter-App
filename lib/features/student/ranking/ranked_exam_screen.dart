import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/leaderboard_model.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/ranking_service.dart';
import '../../../services/streak_service.dart';

/// Monthly Ranked Challenge screen:
/// - Up to 40 random questions
/// - 30 seconds per question (time pressure)
/// - Green/Red feedback for 3 seconds before auto-advancing
/// - Accuracy + Speed Bonus scoring
class RankedExamScreen extends StatefulWidget {
  const RankedExamScreen({
    super.key,
    required this.questions,
    required this.monthKey,
  });

  final List<QuestionModel> questions;
  final String monthKey;

  @override
  State<RankedExamScreen> createState() => _RankedExamScreenState();
}

class _RankedExamScreenState extends State<RankedExamScreen> {
  final Map<String, String> _answers = {};
  late final Map<String, List<String>> _shuffledChoiceKeysByQuestion;

  int _currentIndex = 0;
  int _remainingSeconds = LeaderboardModel.secondsPerQuestion;
  int _score = 0;
  int _correctCount = 0;
  int _totalTimeSeconds = 0;
  bool _showingFeedback = false;
  bool _finishing = false;

  Timer? _countdownTimer;
  Timer? _feedbackTimer;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _shuffledChoiceKeysByQuestion = {
      for (final q in widget.questions)
        q.id: (q.orderedChoiceKeys.toList()..shuffle(rng)),
    };
    _startQuestionTimer();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _startQuestionTimer() {
    _countdownTimer?.cancel();
    _remainingSeconds = LeaderboardModel.secondsPerQuestion;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_showingFeedback || _finishing) return;

      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        _handleTimeUp();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _handleTimeUp() {
    if (_showingFeedback || _finishing) return;
    _totalTimeSeconds += LeaderboardModel.secondsPerQuestion;
    _showFeedbackAndAdvance();
  }

  void _selectChoice(String choiceKey) {
    if (_showingFeedback || _finishing) return;
    _countdownTimer?.cancel();

    final q = widget.questions[_currentIndex];
    final elapsed =
        (LeaderboardModel.secondsPerQuestion - _remainingSeconds).clamp(
      0,
      LeaderboardModel.secondsPerQuestion,
    );
    _totalTimeSeconds += elapsed;

    final isCorrect = q.isCorrect(choiceKey);
    if (isCorrect) {
      _correctCount++;
      _score += LeaderboardModel.calculateQuestionPoints(
        isCorrect: true,
        remainingSeconds: _remainingSeconds,
      );
    }

    setState(() {
      _answers[q.id] = choiceKey;
    });

    _showFeedbackAndAdvance();
  }

  void _showFeedbackAndAdvance() {
    setState(() => _showingFeedback = true);
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(
      const Duration(seconds: LeaderboardModel.feedbackDurationSeconds),
      () {
        if (!mounted) return;
        if (_currentIndex >= widget.questions.length - 1) {
          setState(() => _showingFeedback = false);
          _finishRankedChallenge();
        } else {
          setState(() {
            _showingFeedback = false;
            _currentIndex++;
          });
          _startQuestionTimer();
        }
      },
    );
  }

  Future<void> _finishRankedChallenge() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    _countdownTimer?.cancel();
    _feedbackTimer?.cancel();

    final auth = context.read<AuthProvider>();
    final user = auth.user;
    final uid = user?.id ?? 'anonymous';
    final displayName = user?.displayName ?? 'Reviewer';
    final total = widget.questions.length;
    final accuracy = total > 0 ? (_correctCount / total) * 100.0 : 0.0;

    FirebaseDatabaseService? db;
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final submitResult = await RankingService.instance.submitDailyQuiz(
      uid: uid,
      displayName: displayName,
      monthKey: widget.monthKey,
      todayScore: _score,
      todayCorrect: _correctCount,
      todayTotal: total,
      todayTimeSeconds: _totalTimeSeconds,
      db: db,
    );
    await StreakService.instance.recordQuizCompletion(uid, db: db);

    if (!mounted) return;

    final updated = submitResult.entry;
    final penaltyApplied = submitResult.penaltyApplied;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Colors.amber),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Daily Quiz Complete')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '+$_score pts earned today',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.correct(context),
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (penaltyApplied > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '-$penaltyApplied pts missed-day penalty',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.wrong(context),
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Monthly Total: ${updated.score} pts',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Today\'s Correct: $_correctCount / $total (${accuracy.toStringAsFixed(1)}%)'),
            Text('Days Played This Month: ${updated.daysCompleted}'),
            Text('Time Used: ${_totalTimeSeconds ~/ 60}m ${_totalTimeSeconds % 60}s'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              Navigator.of(context).pop(true);
            },
            child: const Text('View Rankings'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Monthly Ranked')),
        body: const Center(child: Text('No questions available.')),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final q = widget.questions[_currentIndex];
    final selectedChoice = _answers[q.id];
    final timerLow = _remainingSeconds <= 10;
    final timerColor = timerLow ? AppColors.wrong(context) : scheme.primary;
    final correctColor = AppColors.correct(context);
    final wrongColor = AppColors.wrong(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Leave Ranked Challenge?'),
            content: const Text(
              'If you exit now, your current progress will not be submitted.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Stay'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Exit'),
              ),
            ],
          ),
        );
        if (leave == true && mounted) {
          nav.pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daily Quiz'),
          actions: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: AppSpacing.md),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: timerLow
                      ? timerColor.withValues(alpha: 0.16)
                      : scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: timerLow ? timerColor : scheme.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer, size: 16, color: timerColor),
                    const SizedBox(width: 4),
                    Text(
                      '${_remainingSeconds}s',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: timerColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Question ${_currentIndex + 1} of ${widget.questions.length}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$_score pts',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: (_currentIndex + 1) / widget.questions.length,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                    if (_showingFeedback) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Next question in 3 seconds...',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Text(
                                q.question,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ...(_shuffledChoiceKeysByQuestion[q.id] ??
                                  q.orderedChoiceKeys)
                              .map((choiceKey) {
                            final choiceText = q.choices[choiceKey]!;
                            final isSelected = selectedChoice == choiceKey;
                            final isCorrect = q.isCorrect(choiceKey);

                            Color? tileColor;
                            Color borderColor = theme.dividerColor;
                            double borderWidth = 1;
                            IconData icon = Icons.radio_button_unchecked;
                            Color iconColor = theme.hintColor;
                            String? badge;
                            Color? badgeColor;

                            if (_showingFeedback) {
                              if (isCorrect) {
                                tileColor = correctColor.withValues(alpha: 0.16);
                                borderColor = correctColor;
                                borderWidth = 2;
                                icon = Icons.check_circle;
                                iconColor = correctColor;
                                badge = isSelected
                                    ? 'Selected · Correct'
                                    : 'Correct Answer';
                                badgeColor = correctColor;
                              } else if (isSelected) {
                                tileColor = wrongColor.withValues(alpha: 0.16);
                                borderColor = wrongColor;
                                borderWidth = 2;
                                icon = Icons.cancel;
                                iconColor = wrongColor;
                                badge = 'Selected · Wrong';
                                badgeColor = wrongColor;
                              }
                            }

                            return Container(
                              margin:
                                  const EdgeInsets.only(bottom: AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: tileColor,
                                border: Border.all(
                                  color: borderColor,
                                  width: borderWidth,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ListTile(
                                leading: Icon(icon, color: iconColor),
                                title: Text(
                                  choiceText,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: isSelected ||
                                            (_showingFeedback && isCorrect)
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                subtitle: badge == null
                                    ? null
                                    : Text(
                                        badge,
                                        style: TextStyle(
                                          color: badgeColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                onTap: _showingFeedback
                                    ? null
                                    : () => _selectChoice(choiceKey),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
