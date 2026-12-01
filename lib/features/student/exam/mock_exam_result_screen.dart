import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/question_model.dart';
import '../../../widgets/report_question_dialog.dart';

/// Comprehensive exam results display screen showing score, pass/fail status,
/// category accuracy breakdown, and detailed question answer review.
class MockExamResultScreen extends StatefulWidget {
  const MockExamResultScreen({
    super.key,
    required this.result,
    required this.questions,
  });

  final ExamResultModel result;
  final List<QuestionModel> questions;

  @override
  State<MockExamResultScreen> createState() => _MockExamResultScreenState();
}

class _MockExamResultScreenState extends State<MockExamResultScreen> {
  bool _reviewingMode = false;
  int _reviewIndex = 0;

  bool get _passed => widget.result.accuracy >= 80.0;

  Map<String, List<QuestionModel>> get _questionsByCategory {
    final Map<String, List<QuestionModel>> grouped = {};
    for (final q in widget.questions) {
      grouped.putIfAbsent(q.category, () => []).add(q);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = widget.result;

    if (_reviewingMode) {
      return _buildReviewingView(context);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exam Performance Summary'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Pass / Fail Banner
                Card(
                  color: _passed ? Colors.green.shade100 : Colors.red.shade100,
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        Icon(
                          _passed ? Icons.emoji_events : Icons.highlight_off,
                          size: 64,
                          color: _passed ? Colors.green.shade800 : Colors.red.shade800,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _passed ? 'EXAMINATION PASSED!' : 'DID NOT PASS',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: _passed ? Colors.green.shade900 : Colors.red.shade900,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Passing Grade Threshold: 80.0%',
                          style: TextStyle(
                            color: _passed ? Colors.green.shade800 : Colors.red.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Scorecard details
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Score Breakdown', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatItem('Score', '${result.correctAnswers}/${result.totalQuestions}', Colors.blue),
                            _buildStatItem('Accuracy', '${result.accuracy.toStringAsFixed(1)}%', _passed ? Colors.green : Colors.red),
                            _buildStatItem('Time', '${result.timeUsedSeconds ~/ 60}m ${result.timeUsedSeconds % 60}s', Colors.purple),
                          ],
                        ),
                        const Divider(height: AppSpacing.xl),
                        Row(
                          children: [
                            Expanded(child: Text('Correct: ${result.correctAnswers}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))),
                            Expanded(child: Text('Incorrect: ${result.wrongAnswers}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                            Expanded(child: Text('Unanswered: ${result.unanswered}', style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Category Accuracy Breakdown
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Category Accuracy Breakdown', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        ..._questionsByCategory.entries.map((entry) {
                          final category = entry.key;
                          final catQuestions = entry.value;
                          int catCorrect = 0;

                          for (final q in catQuestions) {
                            final detail = result.answers[q.id];
                            if (detail?.correct == true) catCorrect++;
                          }

                          final catAcc = catQuestions.isNotEmpty
                              ? (catCorrect / catQuestions.length)
                              : 0.0;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(category, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text('$catCorrect/${catQuestions.length} (${(catAcc * 100).toStringAsFixed(1)}%)'),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: catAcc,
                                  backgroundColor: Colors.grey.shade200,
                                  color: catAcc >= 0.8 ? Colors.green : (catAcc >= 0.6 ? Colors.orange : Colors.red),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Action Buttons
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(AppSpacing.md),
                  ),
                  icon: const Icon(Icons.find_in_page_outlined),
                  label: const Text('Review Detailed Question Answers'),
                  onPressed: () => setState(() {
                    _reviewingMode = true;
                    _reviewIndex = 0;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(AppSpacing.md),
                  ),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Return to Home Dashboard'),
                  onPressed: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
      ],
    );
  }

  Widget _buildReviewingView(BuildContext context) {
    final theme = Theme.of(context);
    final q = widget.questions[_reviewIndex];
    final detail = widget.result.answers[q.id];
    final selectedChoice = detail?.selected ?? '';
    final isCorrect = detail?.correct ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text('Review (${_reviewIndex + 1}/${widget.questions.length})'),
        actions: [
          IconButton(
            tooltip: 'Exit Review',
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _reviewingMode = false),
          ),
          IconButton(
            tooltip: 'Report Question',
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              color: isCorrect ? Colors.green.shade100 : Colors.red.shade100,
              child: Row(
                children: [
                  Icon(
                    isCorrect ? Icons.check_circle : Icons.cancel,
                    color: isCorrect ? Colors.green.shade900 : Colors.red.shade900,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    isCorrect ? 'Correct Answer' : (selectedChoice.isEmpty ? 'Unanswered' : 'Incorrect Answer'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isCorrect ? Colors.green.shade900 : Colors.red.shade900,
                    ),
                  ),
                  const Spacer(),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(q.category),
                    labelStyle: const TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(q.question, style: theme.textTheme.titleMedium),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ...q.choices.entries.map((entry) {
                      final choiceKey = entry.key;
                      final choiceText = entry.value;
                      final isAnswerKey = choiceKey.trim().toUpperCase() == q.correctAnswer.trim().toUpperCase();
                      final isUserChoice = choiceKey.trim().toUpperCase() == selectedChoice.trim().toUpperCase();
                      final correctColor = AppColors.correct(context);
                      final wrongColor = AppColors.wrong(context);

                      Color? bg;
                      Color borderColor = theme.dividerColor;
                      double borderWidth = 1;
                      IconData icon = Icons.circle_outlined;
                      Color iconColor = theme.hintColor;

                      if (isAnswerKey) {
                        bg = correctColor.withValues(alpha: 0.16);
                        borderColor = correctColor;
                        borderWidth = 2;
                        icon = Icons.check_circle;
                        iconColor = correctColor;
                      } else if (isUserChoice) {
                        bg = wrongColor.withValues(alpha: 0.16);
                        borderColor = wrongColor;
                        borderWidth = 2;
                        icon = Icons.cancel;
                        iconColor = wrongColor;
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: bg,
                          border: Border.all(
                            color: borderColor,
                            width: borderWidth,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: ListTile(
                          leading: Icon(icon, color: iconColor),
                          title: Text(
                            '$choiceKey) $choiceText',
                            style: TextStyle(
                              color: theme.colorScheme.onSurface,
                              fontWeight: (isAnswerKey || isUserChoice)
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    }),
                    if (q.explanation.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Explanation', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(q.explanation),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Previous'),
                    onPressed: _reviewIndex > 0 ? () => setState(() => _reviewIndex--) : null,
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Next'),
                    onPressed: _reviewIndex < widget.questions.length - 1 ? () => setState(() => _reviewIndex++) : null,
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
