import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/id_generator.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../repositories/user_repository.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../widgets/report_question_dialog.dart';
import 'mock_exam_result_screen.dart';
import 'mock_exam_setup_screen.dart';

/// Active timed mock examination screen with live countdown timer and question grid palette.
class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.questions,
    required this.preset,
    this.initialSession,
  });

  final List<QuestionModel> questions;
  final MockExamPreset preset;
  final ExamSessionModel? initialSession;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen> {
  late int _currentIndex;
  late Map<String, String> _answers; // questionId -> choiceKey
  late Set<String> _flagged;
  late int _remainingSeconds;
  Timer? _timer;
  late DateTime _startedAt;
  late final Map<String, List<String>> _shuffledChoiceKeysByQuestion;
  bool _submitting = false;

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
      final elapsed = DateTime.now().toUtc().difference(_startedAt).inSeconds;
      final totalSec = widget.preset.durationMinutes * 60;
      _remainingSeconds = (totalSec - elapsed).clamp(0, totalSec);
    } else {
      _currentIndex = 0;
      _answers = {};
      _startedAt = DateTime.now().toUtc();
      _remainingSeconds = widget.preset.durationMinutes * 60;
    }
    _flagged = {};
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _remainingSeconds = 0;
        _submitExam(autoSubmit: true);
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];

  void _selectChoice(String choiceKey) {
    setState(() {
      _answers[_currentQuestion.id] = choiceKey;
    });
    _saveProgress();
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
        unanswered++;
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
    final totalSec = widget.preset.durationMinutes * 60;
    final timeUsed = totalSec - _remainingSeconds;

    final result = ExamResultModel(
      id: IdGenerator.uuid(),
      userId: uid,
      mode: ExamMode.mock,
      category: widget.preset.title,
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
      await db.set(FirebasePaths.examResult(result.id), result.toMap());
      if (uid != 'anonymous') {
        await userRepo.recordWeakTopicOutcomes(
          uid: uid,
          questions: widget.questions,
          userAnswers: _answers,
        );
      }
      await LocalStorageService.instance.clearExamSession(uid);
    } catch (_) {
      // Non-blocking fallback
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
                        setState(() => _currentIndex = index);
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
    final timerLow = _remainingSeconds < 300; // less than 5 mins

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
          title: Row(
            children: [
              Icon(
                Icons.timer,
                color: timerLow ? Colors.red : null,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                _formatTimer(_remainingSeconds),
                style: TextStyle(
                  color: timerLow ? Colors.red : null,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Question Palette',
              icon: const Icon(Icons.grid_view),
              onPressed: _showQuestionPalette,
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
              // Progress header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Text(
                      'Question ${_currentIndex + 1} of ${widget.questions.length}',
                      style: theme.textTheme.titleSmall,
                    ),
                    const Spacer(),
                    Text(
                      'Answered: ${_answers.length}/${widget.questions.length}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                    ),
                  ],
                ),
              ),
              LinearProgressIndicator(
                value: (_currentIndex + 1) / widget.questions.length,
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        elevation: 2,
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

                        return Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.dividerColor,
                              width: isSelected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ListTile(
                            leading: Icon(
                              isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.hintColor,
                            ),
                            title: Text(
                              choiceText,
                              style: TextStyle(
                                fontWeight:
                                    isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            onTap: () => _selectChoice(choiceKey),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Bottom Navigation Controls
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.dividerColor)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Previous'),
                      onPressed: _currentIndex > 0
                          ? () => setState(() => _currentIndex--)
                          : null,
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _currentIndex == widget.questions.length - 1
                            ? Colors.green
                            : null,
                        foregroundColor: _currentIndex == widget.questions.length - 1
                            ? Colors.white
                            : null,
                      ),
                      icon: Icon(_currentIndex == widget.questions.length - 1
                          ? Icons.check_circle
                          : Icons.arrow_forward),
                      label: Text(_currentIndex == widget.questions.length - 1
                          ? 'Submit Exam'
                          : 'Next'),
                      onPressed: () {
                        if (_currentIndex == widget.questions.length - 1) {
                          _submitExam();
                        } else {
                          setState(() => _currentIndex++);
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
