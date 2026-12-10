import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  quick('Quick Timed Exam', 20, 25),           // 20 Qs, 25 min
  custom('Custom Mock Exam', 20, 25);          // User-defined question count

  const MockExamPreset(this.title, this.questionCount, this.durationMinutes);
  final String title;
  final int questionCount;
  final int durationMinutes;
}

/// Setup screen for launching a timed mock exam.
class MockExamSetupScreen extends StatefulWidget {
  const MockExamSetupScreen({super.key, this.initialCategory});

  final String? initialCategory;

  @override
  State<MockExamSetupScreen> createState() => _MockExamSetupScreenState();
}

class _MockExamSetupScreenState extends State<MockExamSetupScreen> {
  static const List<int> _timePressureOptions = [10, 15, 20, 30];

  MockExamPreset _selectedPreset = MockExamPreset.standard;
  String? _selectedCategory; // null = All Categories
  final TextEditingController _customCountController =
      TextEditingController(text: '20');
  bool _timePressure = false;
  int _secondsPerQuestion = 10;
  ExamSessionModel? _savedExam;
  bool _loadingSaved = true;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _checkSavedExam();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<QuestionProvider>();
      if (provider.allQuestionsByCategory.isEmpty) {
        provider.loadAllQuestions(activeOnly: false);
      }
    });
  }

  @override
  void dispose() {
    _customCountController.dispose();
    super.dispose();
  }

  List<QuestionModel> _filteredQuestions(QuestionProvider provider) {
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      return provider.allQuestionsByCategory.values
          .expand((list) => list)
          .toList();
    }
    return List<QuestionModel>.from(
      provider.allQuestionsByCategory[_selectedCategory] ?? const [],
    );
  }

  String? _customCountError(int availableCount) {
    if (_selectedPreset != MockExamPreset.custom || availableCount <= 0) {
      return null;
    }
    final raw = _customCountController.text.trim();
    if (raw.isEmpty) {
      return 'Enter a number between 1 and $availableCount';
    }
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1) {
      return 'Must be at least 1';
    }
    if (parsed > availableCount) {
      return 'Cannot exceed $availableCount available questions';
    }
    return null;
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
    final available = _filteredQuestions(questionProvider);

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No exam questions available for the selected category.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    int desiredCount;
    if (_selectedPreset == MockExamPreset.custom) {
      final parsed = int.tryParse(_customCountController.text.trim()) ?? 0;
      if (parsed < 1 || parsed > available.length) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please enter between 1 and ${available.length} questions.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      desiredCount = parsed;
    } else {
      desiredCount = _selectedPreset.questionCount;
    }

    final count = desiredCount > available.length ? available.length : desiredCount;
    final durationMinutes = _selectedPreset == MockExamPreset.custom
        ? (count * 1.2).ceil().clamp(1, 240).toInt()
        : _selectedPreset.durationMinutes;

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
          categoryLabel: _selectedCategory ?? _selectedPreset.title,
          durationMinutes: durationMinutes,
          secondsPerQuestion: _timePressure ? _secondsPerQuestion : null,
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
    final questionProvider = context.watch<QuestionProvider>();
    final categories = questionProvider.allQuestionsByCategory.keys.toList()
      ..sort();
    final availableCount = _filteredQuestions(questionProvider).length;
    final customError = _customCountError(availableCount);
    final canStart = availableCount > 0 && customError == null;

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
                const SizedBox(height: AppSpacing.md),

                if (questionProvider.isLoading) const LinearProgressIndicator(),
                DropdownButtonFormField<String?>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Select Category',
                    helperText: questionProvider.isLoading
                        ? 'Loading questions...'
                        : '$availableCount question${availableCount == 1 ? '' : 's'} available',
                    prefixIcon: const Icon(Icons.category_outlined),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Categories'),
                    ),
                    ...categories.map(
                      (cat) => DropdownMenuItem<String?>(
                        value: cat,
                        child: Text(cat),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() {
                    _selectedCategory = val;
                    final newMax = _filteredQuestions(questionProvider).length;
                    final current =
                        int.tryParse(_customCountController.text.trim());
                    if (current != null && newMax > 0 && current > newMax) {
                      _customCountController.text = '$newMax';
                    }
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Presets Cards
                ...MockExamPreset.values.map((preset) {
                  final selected = _selectedPreset == preset;
                  final subtitleText = preset == MockExamPreset.custom
                      ? 'Choose how many questions to take (up to $availableCount)'
                      : '${preset.questionCount} Questions  •  ${preset.durationMinutes} Minutes';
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
                          preset == MockExamPreset.custom
                              ? Icons.tune
                              : Icons.assignment_outlined,
                          color: selected ? Colors.white : theme.iconTheme.color,
                        ),
                      ),
                      title: Text(
                        preset.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(subtitleText),
                      trailing: selected
                          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                          : null,
                      onTap: () => setState(() => _selectedPreset = preset),
                    ),
                  );
                }),

                if (_selectedPreset == MockExamPreset.custom) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _customCountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      _MaxIntInputFormatter(
                        max: availableCount > 0 ? availableCount : null,
                      ),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Number of Exam Questions',
                      hintText: availableCount > 0
                          ? 'Enter 1 - $availableCount'
                          : 'Enter number of questions',
                      errorText: customError,
                      prefixIcon: const Icon(Icons.format_list_numbered),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],

                const SizedBox(height: AppSpacing.md),

                // Time Pressure Mode
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Time Pressure Mode (${_secondsPerQuestion}s / question)',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Marks unanswered question wrong when time runs out and moves to the next question.',
                          ),
                          value: _timePressure,
                          onChanged: (val) => setState(() => _timePressure = val),
                        ),
                        if (_timePressure) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            children: _timePressureOptions
                                .map(
                                  (sec) => ChoiceChip(
                                    label: Text('${sec}s'),
                                    selected: _secondsPerQuestion == sec,
                                    onSelected: (selected) {
                                      if (selected) {
                                        setState(() => _secondsPerQuestion = sec);
                                      }
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                      ],
                    ),
                  ),
                ),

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
                  onPressed: canStart ? _startExam : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MaxIntInputFormatter extends TextInputFormatter {
  const _MaxIntInputFormatter({required this.max});

  final int? max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    final parsed = int.tryParse(text);
    if (parsed == null) return oldValue;
    final limit = max;
    if (limit != null && parsed > limit) return oldValue;
    return newValue;
  }
}
