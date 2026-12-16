import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/id_generator.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../repositories/user_repository.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../services/offline_sync_service.dart';
import '../../../services/streak_service.dart';
import '../../../widgets/report_question_dialog.dart';
import 'mock_exam_result_screen.dart';
import 'mock_exam_setup_screen.dart';

/// Active timed mock examination screen with live countdown timer and question grid palette.
class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.questions,
    required this.preset,
    this.categoryLabel,
    this.durationMinutes,
    this.secondsPerQuestion,
    this.initialSession,
  });

  final List<QuestionModel> questions;
  final MockExamPreset preset;
  final String? categoryLabel;
  final int? durationMinutes;
  final int? secondsPerQuestion;
  final ExamSessionModel? initialSession;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen> {
  late int _currentIndex;
  late Map<String, String> _answers; // questionId -> choiceKey
  late Set<String> _flagged;
  final Set<String> _timedOutIds = <String>{};
  late int _remainingSeconds;
  Timer? _timer;
  Timer? _feedbackTimer;
  late DateTime _startedAt;
  late final Map<String, List<String>> _shuffledChoiceKeysByQuestion;
  bool _submitting = false;
  bool _showingFeedback = false;

  bool get _isTimePressure => widget.secondsPerQuestion != null;
  int get _totalDurationMinutes =>
      widget.durationMinutes ?? widget.preset.durationMinutes;

  @override
  void initState() {
    super.initState();
    _shuffledChoiceKeysByQuestion = {
      for (final q in widget.questions)
        q.id: (List<String>.from(q.orderedChoiceKeys)..shuffle()),
    };
    if (widget.initialSession != null) {
      _currentIndex = widget.initialSession!.currentIndex;
      _answers = Map<String, String>.from(widget.initialSession!.answers);
      _startedAt = widget.initialSession!.startedAt;
      if (_isTimePressure) {
        _remainingSeconds = widget.secondsPerQuestion!;
      } else {
        final elapsed = DateTime.now().toUtc().difference(_startedAt).inSeconds;
        final totalSec = _totalDurationMinutes * 60;
        _remainingSeconds = (totalSec - elapsed).clamp(0, totalSec);
      }
    } else {
      _currentIndex = 0;
      _answers = {};
      _startedAt = DateTime.now().toUtc();
      _remainingSeconds = _isTimePressure
          ? widget.secondsPerQuestion!
          : _totalDurationMinutes * 60;
    }
    _flagged = {};
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        if (_isTimePressure) {
          _handleQuestionTimeUp();
        } else {
          timer.cancel();
          _remainingSeconds = 0;
          _submitExam(autoSubmit: true);
        }
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _handleQuestionTimeUp() {
    if (!mounted || _submitting) return;
    final currentQ = _currentQuestion;
    if (!_answers.containsKey(currentQ.id)) {
      _timedOutIds.add(currentQ.id);
    }

    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _remainingSeconds = widget.secondsPerQuestion!;
      });
      _saveProgress();
    } else {
      _timer?.cancel();
      _remainingSeconds = 0;
      _submitExam(autoSubmit: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _feedbackTimer?.cancel();
    super.dispose();
  }

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];

  void _jumpToQuestion(int index) {
    if (index < 0 || index >= widget.questions.length) return;
    _feedbackTimer?.cancel();
    setState(() {
      _currentIndex = index;
      _showingFeedback = false;
      if (_isTimePressure) {
        _remainingSeconds = widget.secondsPerQuestion!;
      }
    });
  }

  void _selectChoice(String choiceKey) {
    if (_showingFeedback ||
        _submitting ||
        _answers.containsKey(_currentQuestion.id)) {
      return;
    }
    setState(() {
      _answers[_currentQuestion.id] = choiceKey;
      _showingFeedback = true;
    });
    _saveProgress();

    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _submitting) return;
      if (_currentIndex < widget.questions.length - 1) {
        setState(() {
          _currentIndex++;
          _showingFeedback = false;
          if (_isTimePressure) {
            _remainingSeconds = widget.secondsPerQuestion!;
          }
        });
      } else {
        setState(() => _showingFeedback = false);
        _submitExam(autoSubmit: true);
      }
    });
  }

  void _toggleFlag() {
    final qId = _currentQuestion.id;
    setState(() {
      if (_flagged.contains(qId)) {
        _flagged.remove(qId);
      } else {
        _flagged.add(qId);
      }
    });
  }

  Future<void> _saveProgress() async {
    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null) return;

    final session = ExamSessionModel(
      sessionId: widget.initialSession?.sessionId ?? IdGenerator.uuid(),
      userId: uid,
      mode: ExamMode.mock,
      category: widget.preset.title,
      questionIds: widget.questions.map((q) => q.id).toList(),
      currentIndex: _currentIndex,
      answers: _answers,
      startedAt: _startedAt,
      updatedAt: DateTime.now().toUtc(),
      completed: false,
    );
    await LocalStorageService.instance.saveExamSession(session);
  }

  Future<void> _submitExam({bool autoSubmit = false}) async {
    if (_submitting) return;

    if (!autoSubmit) {
      final unansweredCount = widget.questions.length - _answers.length;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit Mock Examination?'),
          content: Text(
            unansweredCount > 0
                ? 'You have $unansweredCount unanswered question(s). Are you sure you want to submit now?'
                : 'Are you sure you want to finalize and submit your exam?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Continue Exam'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Submit Exam'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    if (!mounted) return;
    setState(() => _submitting = true);
    _timer?.cancel();

    final uid = context.read<AuthProvider>().user?.id ?? 'anonymous';
    int correct = 0;
    int wrong = 0;
    int unanswered = 0;
    final Map<String, AnswerDetail> answerDetails = {};

    for (final q in widget.questions) {
      final selected = _answers[q.id];
      if (selected == null || selected.isEmpty) {
        if (_timedOutIds.contains(q.id)) {
          wrong++;
        } else {
          unanswered++;
        }
        answerDetails[q.id] = const AnswerDetail(selected: '', correct: false);
      } else {
        final isCorrect =
            selected.trim().toUpperCase() == q.correctAnswer.trim().toUpperCase();
        if (isCorrect) {
          correct++;
        } else {
          wrong++;
        }
        answerDetails[q.id] = AnswerDetail(selected: selected, correct: isCorrect);
      }
    }

    final total = widget.questions.length;
    final accuracy = total > 0 ? (correct / total) * 100.0 : 0.0;
    final timeUsed = DateTime.now().toUtc().difference(_startedAt).inSeconds;

    final result = ExamResultModel(
      id: IdGenerator.uuid(),
      userId: uid,
      mode: ExamMode.mock,
      category: widget.categoryLabel ?? widget.preset.title,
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

    // Save exam result, weak topics, and spaced repetition schedules to database
    try {
      final db = context.read<FirebaseDatabaseService>();
      final userRepo = context.read<UserRepository>();
      try {
        await db.set(FirebasePaths.examResult(result.id), result.toMap());
      } catch (_) {
        if (uid != 'anonymous') {
          await OfflineSyncService.instance.enqueueExamResult(result);
        }
      }
      if (uid != 'anonymous') {
        await userRepo.recordWeakTopicOutcomes(
          uid: uid,
          questions: widget.questions,
          userAnswers: _answers,
        );
      }
      await StreakService.instance.recordQuizCompletion(uid, db: db);
      await LocalStorageService.instance.clearExamSession(uid);
    } catch (_) {
      if (uid != 'anonymous') {
        await OfflineSyncService.instance.enqueueExamResult(result);
      }
    }

    if (!mounted) return;

    // Navigate replacement to MockExamResultScreen
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MockExamResultScreen(
          result: result,
          questions: widget.questions,
        ),
      ),
    );
  }

  void _showQuestionPalette() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Container(
          height: MediaQuery.of(sheetContext).size.height * 0.6,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question Navigation Palette',
                    style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: widget.questions.length,
                  itemBuilder: (ctx, index) {
                    final q = widget.questions[index];
                    final isAnswered = _answers.containsKey(q.id);
                    final isFlagged = _flagged.contains(q.id);
                    final isCurrent = index == _currentIndex;

                    Color bg = Colors.grey.shade200;
                    Color fg = Colors.black87;

                    if (isAnswered) {
                      bg = Colors.indigo.shade100;
                      fg = Colors.indigo.shade900;
                    }
                    if (isFlagged) {
                      bg = Colors.amber.shade200;
                      fg = Colors.brown;
                    }
                    if (isCurrent) {
                      bg = Colors.indigo;
                      fg = Colors.white;
                    }

                    return InkWell(
                      onTap: () {
                        _jumpToQuestion(index);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: bg,
                          border: Border.all(
                            color: isCurrent ? Colors.black : Colors.transparent,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatTimer(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _currentQuestion;
    final selectedChoice = _answers[q.id];
    final isFlagged = _flagged.contains(q.id);
    final timerLow = _isTimePressure
        ? _remainingSeconds <= 3
        : _remainingSeconds < 300; // less than 5 mins

    final scheme = theme.colorScheme;
    final timerColor = timerLow ? AppColors.wrong(context) : scheme.primary;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Exit Examination?'),
            content: const Text(
              'Your exam progress will be saved, but the timer will continue running.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Stay'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Exit to Setup'),
              ),
            ],
          ),
        );
        if (leave == true && mounted) {
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mock Exam'),
          actions: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 4),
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
                      _isTimePressure
                          ? '${_remainingSeconds}s / Q'
                          : _formatTimer(_remainingSeconds),
                      style: TextStyle(
                        fontSize: 13,
                        color: timerColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!_isTimePressure)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Question Palette',
                icon: const Icon(Icons.grid_view),
                onPressed: _showQuestionPalette,
              ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: isFlagged ? 'Unflag Question' : 'Flag Question',
              icon: Icon(
                isFlagged ? Icons.bookmark : Icons.bookmark_border,
                color: isFlagged ? Colors.amber : null,
              ),
              onPressed: _toggleFlag,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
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
              // Progress & Meta Header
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
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_answers.length}/${widget.questions.length}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Text(
                              q.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _ExamMetaChip(
                          icon: Icons.verified,
                          iconColor: scheme.primary,
                          label: 'Passing: 80%',
                        ),
                        _ExamMetaChip(
                          label: _isTimePressure
                              ? 'Time Pressure: ${widget.secondsPerQuestion}s/Q'
                              : 'Timed Simulation',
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
                          if (!_isTimePressure &&
                              widget.questions.length > 1) ...[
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
                                      _ExamJumpPill(
                                        index: i,
                                        isCurrent: i == _currentIndex,
                                        isAnswered: _answers.containsKey(
                                          widget.questions[i].id,
                                        ),
                                        onTap: () => _jumpToQuestion(i),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Text(
                            q.question,
                            style: theme.textTheme.titleMedium?.copyWith(
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Choices list (shuffled, bulleted without letter prefixes)
                      ...(_shuffledChoiceKeysByQuestion[q.id] ??
                              q.orderedChoiceKeys)
                          .map((choiceKey) {
                        final choiceText = q.choices[choiceKey]!;
                        final isSelected = selectedChoice == choiceKey;
                        final isCorrect = q.isCorrect(choiceKey);
                        final isQuestionLocked =
                            _showingFeedback || selectedChoice != null;
                        final correctColor = AppColors.correct(context);
                        final wrongColor = AppColors.wrong(context);

                        Color? tileColor;
                        Color borderColor = theme.dividerColor;
                        double borderWidth = 1;
                        IconData icon = Icons.radio_button_unchecked;
                        Color iconColor = theme.hintColor;

                        if (isQuestionLocked) {
                          if (isCorrect) {
                            tileColor = correctColor.withValues(alpha: 0.16);
                            borderColor = correctColor;
                            borderWidth = 2;
                            icon = Icons.check_circle;
                            iconColor = correctColor;
                          } else if (isSelected) {
                            tileColor = wrongColor.withValues(alpha: 0.16);
                            borderColor = wrongColor;
                            borderWidth = 2;
                            icon = Icons.cancel;
                            iconColor = wrongColor;
                          }
                        } else if (isSelected) {
                          borderColor = theme.colorScheme.primary;
                          borderWidth = 2;
                          icon = Icons.radio_button_checked;
                          iconColor = theme.colorScheme.primary;
                        }

                        String? feedbackBadge;
                        Color? feedbackBadgeColor;
                        if (isQuestionLocked) {
                          if (isSelected && isCorrect) {
                            feedbackBadge = 'Selected · Correct';
                            feedbackBadgeColor = correctColor;
                          } else if (isCorrect) {
                            feedbackBadge = 'Correct Answer';
                            feedbackBadgeColor = correctColor;
                          } else if (isSelected) {
                            feedbackBadge = 'Selected · Wrong';
                            feedbackBadgeColor = wrongColor;
                          }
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
                                fontWeight: isSelected ||
                                        (isQuestionLocked && isCorrect)
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            subtitle: feedbackBadge == null
                                ? null
                                : Text(
                                    feedbackBadge,
                                    style: TextStyle(
                                      color: feedbackBadgeColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                            onTap: isQuestionLocked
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
                      onPressed: (!_isTimePressure && _currentIndex > 0)
                          ? () => _jumpToQuestion(_currentIndex - 1)
                          : null,
                    ),
                    FilledButton.icon(
                      style: _currentIndex == widget.questions.length - 1
                          ? FilledButton.styleFrom(
                              backgroundColor: AppColors.correct(context),
                            )
                          : null,
                      icon: Icon(_currentIndex == widget.questions.length - 1
                          ? Icons.check_circle
                          : Icons.arrow_forward),
                      label: Text(_currentIndex == widget.questions.length - 1
                          ? 'Submit Exam'
                          : 'Next (${_currentIndex + 2} of ${widget.questions.length})'),
                      onPressed: () {
                        if (_currentIndex == widget.questions.length - 1) {
                          _submitExam();
                        } else {
                          _jumpToQuestion(_currentIndex + 1);
                        }
                      },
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

class _ExamMetaChip extends StatelessWidget {
  const _ExamMetaChip({
    required this.label,
    this.icon,
    this.iconColor,
  });

  final String label;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: iconColor ?? scheme.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamJumpPill extends StatelessWidget {
  const _ExamJumpPill({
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
