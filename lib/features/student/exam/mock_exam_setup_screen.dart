import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../core/helpers/question_selector.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../models/review_schedule_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import 'mock_exam_screen.dart';

enum MockExamPreset {
  fullCsc('Official CSC Simulation', 170, 190), // 170 Qs, 190 min (3h 10m)
  standard('Standard Mock Exam', 50, 60),      // 50 Qs, 60 min
  quick('Quick Timed Exam', 20, 25);           // 20 Qs, 25 min

  const MockExamPreset(this.title, this.questionCount, this.durationMinutes);
  final String title;
  final int questionCount;
  final int durationMinutes;
}

/// Setup screen for launching a timed mock exam.
class MockExamSetupScreen extends StatefulWidget {
  const MockExamSetupScreen({super.key});

  @override
  State<MockExamSetupScreen> createState() => _MockExamSetupScreenState();
}

class _MockExamSetupScreenState extends State<MockExamSetupScreen> {
  MockExamPreset _selectedPreset = MockExamPreset.standard;
  ExamSessionModel? _savedExam;
  bool _loadingSaved = true;

  @override
  void initState() {
    super.initState();
    _checkSavedExam();
  }

  Future<void> _checkSavedExam() async {
    final uid = context.read<AuthProvider>().user?.id;
    if (uid != null) {
      final session = await LocalStorageService.instance.loadExamSession(uid);
      if (session != null && session.mode == ExamMode.mock) {
        setState(() => _savedExam = session);
      }
    }
    setState(() => _loadingSaved = false);
  }

  Future<void> _startExam() async {
    final questionProvider = context.read<QuestionProvider>();
    if (questionProvider.allQuestionsByCategory.isEmpty) {
      await questionProvider.loadAllQuestions(activeOnly: false);
      if (!mounted) return;
    }
    final available = questionProvider.allQuestionsByCategory.values
        .expand((list) => list)
        .toList();

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No exam questions available. Please import questions first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final count = _selectedPreset.questionCount > available.length
        ? available.length
        : _selectedPreset.questionCount;

    Set<String> completedIds = const {};
    Set<String> weakTopicIds = const {};
    Map<String, ReviewScheduleModel> reviewSchedules = const {};
    final uid = context.read<AuthProvider>().user?.id;
    if (uid != null && uid.isNotEmpty && uid != 'anonymous') {
      try {
        final db = context.read<FirebaseDatabaseService>();
        final completedMap =
            await db.getMap('${FirebasePaths.user(uid)}/completed_questions');
        if (completedMap != null) {
          completedIds = completedMap.keys.toSet();
        }
        final weakMap = await db.getMap(FirebasePaths.weakTopicsOf(uid));
        if (weakMap != null) {
          weakTopicIds = weakMap.keys.toSet();
        }
        final schedMap =
            await db.getMap('${FirebasePaths.reviewSchedules}/$uid');
        if (schedMap != null) {
          reviewSchedules = {
            for (final entry in schedMap.entries)
              entry.key: ReviewScheduleModel.fromMap(
                toStringMap(entry.value),
                id: entry.key,
              ),
          };
        }
      } catch (_) {}
    }
    if (!mounted) return;

    final examQuestions = QuestionSelector.select(
      available: available,
      count: count,
      completedIds: completedIds,
      weakTopicIds: weakTopicIds,
      reviewSchedules: reviewSchedules,
      shuffle: true,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MockExamScreen(
          questions: examQuestions,
          preset: _selectedPreset,
        ),
      ),
    );
  }

  void _resumeExam() {
    if (_savedExam == null) return;
    final questionProvider = context.read<QuestionProvider>();
    final allQuestions = {for (var q in questionProvider.questions) q.id: q};

    final examQuestions = _savedExam!.questionIds
        .map((id) => allQuestions[id])
        .whereType<QuestionModel>()
        .toList();

    if (examQuestions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved mock exam questions could not be loaded.')),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MockExamScreen(
          questions: examQuestions,
          preset: _selectedPreset,
          initialSession: _savedExam,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mock Exam Setup'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loadingSaved)
                  const LinearProgressIndicator()
                else if (_savedExam != null) ...[
                  Card(
                    color: Colors.amber.shade100,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.timer, color: Colors.brown),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                'In-Progress Mock Exam Found',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.brown,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'You have an active mock exam (${_savedExam!.answers.length}/${_savedExam!.total} answered).',
                            style: const TextStyle(color: Colors.brown),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Resume Exam'),
                                onPressed: _resumeExam,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              TextButton(
                                onPressed: () async {
                                  final uid = context.read<AuthProvider>().user?.id;
                                  if (uid != null) {
                                    await LocalStorageService.instance.clearExamSession(uid);
                                    setState(() => _savedExam = null);
                                  }
                                },
                                child: const Text('Discard'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                Text(
                  'Timed Mock Examinations',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Simulate official Civil Service Examination conditions under strict time constraints.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Presets Cards
                ...MockExamPreset.values.map((preset) {
                  final selected = _selectedPreset == preset;
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    shape: RoundedRectangleBorder(
                      side: BorderSide(
                        color: selected ? theme.colorScheme.primary : theme.dividerColor,
                        width: selected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(AppSpacing.sm),
                      leading: CircleAvatar(
                        backgroundColor: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.assignment_outlined,
                          color: selected ? Colors.white : theme.iconTheme.color,
                        ),
                      ),
                      title: Text(
                        preset.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${preset.questionCount} Questions  •  ${preset.durationMinutes} Minutes',
                      ),
                      trailing: selected
                          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                          : null,
                      onTap: () => setState(() => _selectedPreset = preset),
                    ),
                  );
                }),

                const SizedBox(height: AppSpacing.lg),

                // Rules / Information Card
                Card(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.info_outline, color: theme.colorScheme.primary),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Exam Rules',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Text('• Passing Grade: 80% overall accuracy.'),
                        const Text('• Answers are locked upon final submission.'),
                        const Text('• Exam will automatically submit when timer reaches 00:00.'),
                        const Text('• Use the question grid palette to review flagged items.'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Begin Timed Examination', style: TextStyle(fontSize: 16)),
                  onPressed: _startExam,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
