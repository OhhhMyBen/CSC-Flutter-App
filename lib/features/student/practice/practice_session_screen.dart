import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/id_generator.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_history_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../models/streak_model.dart';
import '../../../models/tracked_question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../repositories/user_repository.dart';
import '../../../services/bookmark_service.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../services/offline_sync_service.dart';
import '../../../services/streak_service.dart';
import '../../../widgets/report_question_dialog.dart';

/// Active practice mode screen with immediate answer validation and explanations.
class PracticeSessionScreen extends StatefulWidget {
  const PracticeSessionScreen({
    super.key,
    required this.questions,
    required this.category,
    this.subcategory,
    this.initialSession,
  });

  final List<QuestionModel> questions;
  final String category;
  final String? subcategory;
  final ExamSessionModel? initialSession;

  @override
  State<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends State<PracticeSessionScreen> {
  late int _currentIndex;
  late Map<String, String> _userAnswers; // questionId -> selected choice key
  late Set<String> _flagged;
  late DateTime _startedAt;
  late final Map<String, List<String>> _shuffledChoiceKeysByQuestion;
  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;
  bool _submittedCurrent = false;
  bool _explanationExpanded = true;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _shuffledChoiceKeysByQuestion = {
      for (final q in widget.questions)
        q.id: (List<String>.from(q.orderedChoiceKeys)..shuffle()),
    };
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
    if (widget.initialSession != null) {
      _currentIndex = widget.questions.isEmpty
          ? 0
          : widget.initialSession!.currentIndex
              .clamp(0, widget.questions.length - 1)
              .toInt();
      _userAnswers = Map<String, String>.from(widget.initialSession!.answers);
      _startedAt = widget.initialSession!.startedAt;
    } else {
      _currentIndex = 0;
      _userAnswers = {};
      _startedAt = DateTime.now().toUtc();
    }
    try {
      _flagged = LocalStorageService.instance.getBookmarkedQuestionIds();
    } catch (_) {
      _flagged = {};
    }
    if (_currentIndex < widget.questions.length) {
      final currentId = widget.questions[_currentIndex].id;
      _submittedCurrent = _userAnswers.containsKey(currentId);
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    super.dispose();
  }

  String _formatElapsed(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];

  void _selectChoice(String choiceKey) {
    if (_submittedCurrent) return; // Prevent changing after submission
    setState(() {
      _userAnswers[_currentQuestion.id] = choiceKey;
      _submittedCurrent = true;
    });
    _saveProgress();
  }

  Future<void> _toggleFlag() async {
    final qId = _currentQuestion.id;
    String? uid;
    FirebaseDatabaseService? db;
    try {
      uid = context.read<AuthProvider>().user?.id;
    } catch (_) {}
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final updated = await BookmarkService.instance.toggleBookmark(
      qId,
      uid: uid,
      db: db,
    );
    if (mounted) {
      setState(() => _flagged = updated);
    }
  }

  Future<void> _saveProgress() async {
    String? uid;
    try {
      uid = context.read<AuthProvider>().user?.id;
    } catch (_) {}
    if (uid == null || uid.isEmpty) return;

    try {
      final session = ExamSessionModel(
        sessionId: widget.initialSession?.sessionId ?? IdGenerator.uuid(),
        userId: uid,
        mode: ExamMode.practice,
        category: widget.category,
        questionIds: widget.questions.map((q) => q.id).toList(),
        currentIndex: _currentIndex,
        answers: _userAnswers,
        startedAt: _startedAt,
        updatedAt: DateTime.now().toUtc(),
        completed: false,
      );
      await LocalStorageService.instance.saveExamSession(session);
    } catch (_) {}
  }

  void _nextQuestion() {
    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _submittedCurrent = _userAnswers.containsKey(_currentQuestion.id);
      });
    } else {
      _finishPractice();
    }
  }

  void _previousQuestion() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _submittedCurrent = _userAnswers.containsKey(_currentQuestion.id);
      });
    }
  }

  Future<void> _finishPractice() async {
    if (_finishing) return;
    _finishing = true;
    try {
      AuthProvider? authProvider;
      UserRepository? userRepo;
      FirebaseDatabaseService? dbService;
      try {
        authProvider = context.read<AuthProvider>();
      } catch (_) {}
      try {
        userRepo = context.read<UserRepository>();
      } catch (_) {}
      try {
        dbService = context.read<FirebaseDatabaseService>();
      } catch (_) {}

      final user = authProvider?.user;
      final uid = user?.id ?? '';
      final userIdent = (user?.username.isNotEmpty == true)
          ? user!.username
          : ((user?.email.isNotEmpty == true)
              ? user!.email.split('@').first
              : 'student');

      int correct = 0;
      int wrong = 0;
      int unanswered = 0;
      final Map<String, TrackedQuestionModel> trackedQuestions = {};
      final List<String> completedIds = [];
      final List<Map<String, dynamic>> weakQuestionsList = [];
      final nowTimestamp = DateTime.now().toUtc().toIso8601String();

      for (final q in widget.questions) {
        final selected = _userAnswers[q.id];
        final isAnswered = selected != null && selected.trim().isNotEmpty;
        if (!isAnswered) {
          unanswered++;
        } else {
          final isCorrect = selected.trim().toUpperCase() ==
              q.correctAnswer.trim().toUpperCase();
          if (isCorrect) {
            correct++;
          } else {
            wrong++;
          }
          completedIds.add(q.id);

          if (!isCorrect) {
            weakQuestionsList.add({
              'category': q.category,
              'subcategory': q.subcategory,
              'choices': q.choices,
              'correctAnswer': q.correctAnswer,
              'createdAt': q.createdAt.toIso8601String(),
              'explanation': q.explanation,
              'flaggedTimestamp': nowTimestamp,
              'id': q.id,
              'keywords': q.rawKeywords ?? q.keywords,
              'missedInMode': 'Practice Mode',
              'question': q.question,
              'updatedAt': q.updatedAt.toIso8601String(),
            });
          }
        }

        final isQCorrect = isAnswered &&
            selected.trim().toUpperCase() ==
                q.correctAnswer.trim().toUpperCase();
        trackedQuestions[q.id] = TrackedQuestionModel(
          id: q.id,
          question: q.question,
          userSelection: selected ?? '',
          correctAnswer: q.correctAnswer,
          isCorrect: isQCorrect,
          explanation: q.explanation,
          keywords: q.rawKeywords ?? q.keywords,
        );
      }

      final total = widget.questions.length;
      final accuracy = total > 0 ? (correct / total) * 100.0 : 0.0;
      final timeUsed = DateTime.now().toUtc().difference(_startedAt).inSeconds;

      final sessionId = widget.initialSession?.sessionId ?? IdGenerator.uuid();
      final answerDetails = <String, AnswerDetail>{
        for (final q in widget.questions)
          q.id: AnswerDetail(
            selected: _userAnswers[q.id] ?? '',
            correct: (_userAnswers[q.id]?.trim().isNotEmpty ?? false) &&
                q.isCorrect(_userAnswers[q.id]!.trim()),
          ),
      };
      final practiceResult = ExamResultModel(
        id: sessionId,
        userId: uid.isEmpty ? 'anonymous' : uid,
        mode: ExamMode.practice,
        category: widget.category,
        totalQuestions: total,
        correctAnswers: correct,
        wrongAnswers: wrong,
        unanswered: unanswered,
        accuracy: accuracy,
        startedAt: _startedAt,
        completedAt: DateTime.now().toUtc(),
        timeUsedSeconds: timeUsed,
        answers: answerDetails,
      );
      final historySession = ExamSessionHistoryModel(
        sessionId: sessionId,
        userIdentifier: userIdent,
        category: widget.category,
        correctCount: correct,
        wrongCount: wrong,
        finalScore: correct,
        totalQuestionsCount: total,
        timestamp: nowTimestamp,
        questionsTracked: trackedQuestions,
      );

      // Save to Firebase database, examResults (for analytics), weak topics & spaced repetition
      StreakModel? updatedStreak;
      try {
        if (dbService != null && uid.isNotEmpty && uid != 'anonymous') {
          try {
            await dbService.set(
              FirebasePaths.examResult(practiceResult.id),
              practiceResult.toMap(),
            );
          } catch (_) {
            await OfflineSyncService.instance
                .enqueueExamResult(practiceResult);
          }
        } else if (uid.isNotEmpty && uid != 'anonymous') {
          await OfflineSyncService.instance.enqueueExamResult(practiceResult);
        }
        if (userRepo != null && uid.isNotEmpty && uid != 'anonymous') {
          final userKey = await userRepo.resolveUserKey(
            uid,
            email: user?.email,
            username: user?.username,
          );
          await userRepo.recordPracticeResult(
            userKey: userKey,
            correctCount: correct,
            wrongCount: wrong,
            completedQuestionIds: completedIds,
            weakQuestions: weakQuestionsList,
            historySession: historySession,
          );
          await userRepo.recordWeakTopicOutcomes(
            uid: uid,
            questions: widget.questions,
            userAnswers: _userAnswers,
          );
        } else if (dbService != null && uid.isNotEmpty) {
          final sessionPath =
              FirebasePaths.historySession(uid, historySession.sessionId);
          await dbService.set(sessionPath, historySession.toMap());
        }
        if (uid.isNotEmpty && uid != 'anonymous') {
          await LocalStorageService.instance.clearExamSession(uid);
        }
        updatedStreak = await StreakService.instance.recordQuizCompletion(
          uid.isEmpty ? 'anonymous' : uid,
          db: dbService,
        );
      } catch (_) {
        // Non-blocking write fallback
      }

      if (!mounted) return;

      // Show summary modal
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Row(
            children: [
              Icon(
                accuracy >= 80 ? Icons.stars : Icons.check_circle_outline,
                color: accuracy >= 80 ? Colors.amber : Colors.blue,
              ),
              const SizedBox(width: AppSpacing.sm),
              const Text('Practice Complete'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Score: $correct / $total (${accuracy.toStringAsFixed(1)}%)',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Correct Answers: $correct',
                  style: const TextStyle(color: Colors.green)),
              Text('Incorrect Answers: $wrong',
                  style: const TextStyle(color: Colors.red)),
              Text('Unanswered: $unanswered',
                  style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: AppSpacing.sm),
              Text('Time Spent: ${timeUsed ~/ 60}m ${timeUsed % 60}s'),
              if (updatedStreak != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(
                      color: Colors.deepOrange.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department,
                        size: 18,
                        color: Colors.deepOrange,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          updatedStreak.isUnlockedAt()
                              ? '${updatedStreak.streakCountAt()} Day Streak!'
                              : 'Streak Unlock: ${updatedStreak.unlockProgressAt()}/${StreakModel.daysToUnlock} days',
                          style: const TextStyle(
                            color: Colors.deepOrange,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                setState(() {
                  _submittedCurrent = true;
                });
              },
              child: const Text('Review Answers'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                Navigator.of(context).pop(); // Exit practice session
              },
              child: const Text('Return to Setup'),
            ),
          ],
        ),
      );
    } finally {
      _finishing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleText = widget.subcategory != null && widget.subcategory!.isNotEmpty
        ? '${widget.category} (${widget.subcategory})'
        : '${widget.category} Practice';

    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(titleText)),
        body: const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text(
                'No questions are available for this practice session.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final q = _currentQuestion;
    final selectedChoice = _userAnswers[q.id];
    final isFlagged = _flagged.contains(q.id);
    final scheme = theme.colorScheme;
    final correctCount = widget.questions.where((item) {
      final ans = _userAnswers[item.id];
      return ans != null && item.isCorrect(ans);
    }).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(titleText),
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer, size: 15, color: scheme.primary),
                const SizedBox(width: 4),
                Text(
                  _formatElapsed(_elapsedSeconds),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isFlagged ? 'Unflag Question' : 'Flag Question',
            icon: Icon(
              isFlagged ? Icons.bookmark : Icons.bookmark_border,
              color: isFlagged ? Colors.amber : null,
            ),
            onPressed: _toggleFlag,
          ),
          IconButton(
            tooltip: 'Report Issue',
            icon: const Icon(Icons.report_problem_outlined),
            onPressed: () => ReportQuestionDialog.show(
              context,
              questionId: q.id,
              category: q.category,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress Indicator Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        'Question ${_currentIndex + 1} of ${widget.questions.length}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Text(
                          '$correctCount/${widget.questions.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${widget.questions.length} '
                        '${widget.questions.length == 1 ? 'question' : 'questions'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (q.subcategory.isNotEmpty) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            Icons.menu_book,
                            size: 14,
                            color: scheme.primary,
                          ),
                          label: Text(q.subcategory),
                          labelStyle: const TextStyle(fontSize: 11),
                        ),
                      ],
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
                        // Interactive Question Jump Pills
                        if (widget.questions.length > 1) ...[
                          Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (int i = 0;
                                      i < widget.questions.length;
                                      i++) ...[
                                    if (i > 0) const SizedBox(width: 6),
                                    _PracticeJumpPill(
                                      index: i,
                                      isCurrent: i == _currentIndex,
                                      isAnswered: _userAnswers.containsKey(
                                        widget.questions[i].id,
                                      ),
                                      onTap: () => setState(() {
                                        _currentIndex = i;
                                        _submittedCurrent =
                                            _userAnswers.containsKey(
                                          _currentQuestion.id,
                                        );
                                      }),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // Question text card
                        Card(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 120),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  q.question.isNotEmpty
                                      ? q.question
                                      : 'Question text is unavailable (${q.id}).',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    height: 1.45,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                    // Choice options (shuffled, letterless with inline feedback badge)
                    ...(_shuffledChoiceKeysByQuestion[q.id] ??
                            q.orderedChoiceKeys)
                        .map((choiceKey) {
                      final choiceText = q.choices[choiceKey]!;
                      final isSelected = selectedChoice == choiceKey;
                      final isCorrect = choiceKey.trim().toUpperCase() ==
                          q.correctAnswer.trim().toUpperCase();
                      final correctColor = AppColors.correct(context);
                      final wrongColor = AppColors.wrong(context);

                      Color? tileColor;
                      Color borderColor = theme.dividerColor;
                      double borderWidth = 1;
                      IconData icon = Icons.radio_button_unchecked;
                      Color iconColor = theme.hintColor;
                      String? statusBadge;
                      Color? badgeColor;

                      if (_submittedCurrent) {
                        if (isCorrect && isSelected) {
                          tileColor = correctColor.withValues(alpha: 0.16);
                          borderColor = correctColor;
                          borderWidth = 2;
                          icon = Icons.check_circle;
                          iconColor = correctColor;
                          statusBadge = 'Selected · Correct';
                          badgeColor = correctColor;
                        } else if (isCorrect) {
                          tileColor = correctColor.withValues(alpha: 0.16);
                          borderColor = correctColor;
                          borderWidth = 2;
                          icon = Icons.check_circle;
                          iconColor = correctColor;
                          statusBadge = 'Correct Answer';
                          badgeColor = correctColor;
                        } else if (isSelected) {
                          tileColor = wrongColor.withValues(alpha: 0.16);
                          borderColor = wrongColor;
                          borderWidth = 2;
                          icon = Icons.cancel;
                          iconColor = wrongColor;
                          statusBadge = 'Selected · Wrong';
                          badgeColor = wrongColor;
                        }
                      } else if (isSelected) {
                        borderColor = theme.colorScheme.primary;
                        borderWidth = 2;
                        icon = Icons.radio_button_checked;
                        iconColor = theme.colorScheme.primary;
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                              color: theme.colorScheme.onSurface,
                              fontWeight: isSelected || (_submittedCurrent && isCorrect)
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          subtitle: statusBadge != null
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    statusBadge,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: badgeColor,
                                    ),
                                  ),
                                )
                              : null,
                          onTap: _submittedCurrent
                              ? null
                              : () => _selectChoice(choiceKey),
                        ),
                      );
                    }),

                    if (_submittedCurrent && q.explanation.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Builder(builder: (context) {
                        final isCurrentCorrect = selectedChoice != null &&
                            q.isCorrect(selectedChoice);
                        final fbColor = isCurrentCorrect
                            ? AppColors.correct(context)
                            : AppColors.wrong(context);
                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: fbColor.withValues(alpha: 0.14),
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusLg),
                            border: Border.all(color: fbColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InkWell(
                                onTap: () => setState(() =>
                                    _explanationExpanded = !_explanationExpanded),
                                child: Row(
                                  children: [
                                    Icon(
                                      isCurrentCorrect
                                          ? Icons.check_circle
                                          : Icons.cancel,
                                      color: fbColor,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        isCurrentCorrect
                                            ? 'Correct!'
                                            : 'Incorrect',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: fbColor,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      _explanationExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                              if (_explanationExpanded) ...[
                                const Divider(height: AppSpacing.md),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.lightbulb_outline,
                                      color: scheme.primary,
                                      size: 18,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      'Explanation',
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(q.explanation),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),

            // Bottom Navigation Controls
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Previous'),
                    onPressed: _currentIndex > 0 ? _previousQuestion : null,
                  ),
                  FilledButton.icon(
                    icon: Icon(_currentIndex == widget.questions.length - 1
                        ? Icons.flag
                        : Icons.arrow_forward),
                    label: Text(_currentIndex == widget.questions.length - 1
                        ? 'Finish'
                        : 'Next'),
                    onPressed: _nextQuestion,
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

class _PracticeJumpPill extends StatelessWidget {
  const _PracticeJumpPill({
    required this.index,
    required this.isCurrent,
    required this.isAnswered,
    required this.onTap,
  });

  final int index;
  final bool isCurrent;
  final bool isAnswered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isCurrent
        ? scheme.primary
        : (isAnswered ? scheme.secondaryContainer : scheme.surfaceContainerLow);
    final fg = isCurrent
        ? scheme.onPrimary
        : (isAnswered ? scheme.onSecondaryContainer : scheme.onSurface);
    final border = isCurrent ? scheme.primary : scheme.outlineVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: border),
        ),
        child: Text(
          '${index + 1}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ),
    );
  }
}
