import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quickalert/quickalert.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/local_storage_service.dart';
import 'practice_session_screen.dart';

/// Screen for configuring a practice session (category, question count).
class PracticeSetupScreen extends StatefulWidget {
  const PracticeSetupScreen({super.key});

  @override
  State<PracticeSetupScreen> createState() => _PracticeSetupScreenState();
}

class _PracticeSetupScreenState extends State<PracticeSetupScreen> {
  String? _selectedCategory; // null = All Categories
  String? _selectedSubcategory; // null = All Subcategories
  int _questionCount = 10;
  bool _shuffle = true;
  ExamSessionModel? _savedSession;
  bool _loadingSaved = true;
  bool _startingPractice = false;

  @override
  void initState() {
    super.initState();
    _checkSavedSession();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<QuestionProvider>().loadAllQuestions();
      }
    });
  }

  Future<void> _checkSavedSession() async {
    final uid = context.read<AuthProvider>().user?.id;
    if (uid != null) {
      final session = await LocalStorageService.instance.loadExamSession(uid);
      if (!mounted) return;
      if (session != null && session.mode == ExamMode.practice) {
        setState(() => _savedSession = session);
      }
    }
    if (!mounted) return;
    setState(() => _loadingSaved = false);
  }

  List<String> _availableSubcategories(
    QuestionProvider provider,
    String? category,
  ) {
    if (category == null || category.isEmpty) {
      return const [];
    }
    final questions = provider.allQuestionsByCategory[category] ?? const [];
    final set = <String>{};
    for (final q in questions) {
      final sub = q.subcategory.trim();
      if (sub.isNotEmpty) {
        set.add(sub);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  int _availableQuestionCount(
    QuestionProvider provider,
    String? category,
    String? subcategory,
  ) {
    var list = category == null || category.isEmpty
        ? provider.allQuestionsByCategory.values
            .expand((questions) => questions)
            .toList()
        : (provider.allQuestionsByCategory[category] ?? const []);

    if (subcategory != null && subcategory.isNotEmpty) {
      list = list
          .where((q) =>
              q.subcategory.trim().toLowerCase() ==
              subcategory.trim().toLowerCase())
          .toList();
    }
    return list.length;
  }

  int _questionCountLimit(
    QuestionProvider provider,
    String? category,
    String? subcategory,
  ) {
    final available =
        _availableQuestionCount(provider, category, subcategory);
    if (available <= 0) return 1;
    return available.clamp(1, 50).toInt();
  }

  Future<void> _startPractice() async {
    if (_startingPractice) return;
    setState(() => _startingPractice = true);

    final questionProvider = context.read<QuestionProvider>();
    try {
      if (questionProvider.allQuestionsByCategory.isEmpty) {
        await questionProvider.loadAllQuestions(activeOnly: false);
      }
      if (!mounted) return;

      if (questionProvider.errorMessage != null) {
        await QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: 'Unable to Load Questions',
          text: questionProvider.errorMessage!,
          confirmBtnText: 'Okay',
        );
        return;
      }

      final allQuestions = questionProvider.allQuestionsByCategory.values
          .expand((questions) => questions)
          .toList();
      var available = _selectedCategory == null || _selectedCategory!.isEmpty
          ? allQuestions
          : allQuestions
              .where((q) =>
                  q.category.trim().toLowerCase() ==
                  _selectedCategory!.trim().toLowerCase())
              .toList();

      if (_selectedSubcategory != null && _selectedSubcategory!.isNotEmpty) {
        available = available
            .where((q) =>
                q.subcategory.trim().toLowerCase() ==
                _selectedSubcategory!.trim().toLowerCase())
            .toList();
      }

      if (available.isEmpty) {
        await QuickAlert.show(
          context: context,
          type: QuickAlertType.warning,
          title: 'No Questions Found',
          text: 'There are no questions available for the selected selection.',
          confirmBtnText: 'Okay',
          confirmBtnColor: Theme.of(context).colorScheme.primary,
        );
        return;
      }

      final list = List<QuestionModel>.from(available);
      if (_shuffle) list.shuffle();

      final count = _questionCount.clamp(1, list.length).toInt();
      final selectedQuestions = list.take(count).toList();

      setState(() => _startingPractice = false);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PracticeSessionScreen(
            questions: selectedQuestions,
            category: _selectedCategory ?? 'All Categories',
            subcategory: _selectedSubcategory,
          ),
        ),
      );
    } finally {
      if (mounted && _startingPractice) {
        setState(() => _startingPractice = false);
      }
    }
  }

  void _resumeSavedSession() {
    if (_savedSession == null) return;
    final questionProvider = context.read<QuestionProvider>();
    final allQuestions = {
      for (final q in questionProvider.allQuestionsByCategory.values
          .expand((questions) => questions))
        q.id: q,
    };

    final sessionQuestions = _savedSession!.questionIds
        .map((id) => allQuestions[id])
        .whereType<QuestionModel>()
        .toList();

    if (sessionQuestions.isEmpty) {
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        title: 'Session Error',
        text:
            'Saved session questions could not be found. They may have been deleted.',
        confirmBtnText: 'Close',
      );
      return;
    }

    final savedIndex = _savedSession!.currentIndex;
    final currentQuestionId =
        savedIndex >= 0 && savedIndex < _savedSession!.questionIds.length
            ? _savedSession!.questionIds[savedIndex]
            : null;
    final resumedIndex = currentQuestionId == null
        ? savedIndex.clamp(0, sessionQuestions.length - 1).toInt()
        : sessionQuestions.indexWhere((q) => q.id == currentQuestionId);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PracticeSessionScreen(
          questions: sessionQuestions,
          category: _savedSession!.category,
          initialSession: _savedSession!.copyWith(
            currentIndex: resumedIndex < 0
                ? savedIndex.clamp(0, sessionQuestions.length - 1).toInt()
                : resumedIndex,
          ),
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
    final subcategories = _availableSubcategories(
      questionProvider,
      _selectedCategory,
    );
    final availableQuestionCount = _availableQuestionCount(
      questionProvider,
      _selectedCategory,
      _selectedSubcategory,
    );
    final questionCountLimit = _questionCountLimit(
      questionProvider,
      _selectedCategory,
      _selectedSubcategory,
    );
    final displayedQuestionCount =
        _questionCount.clamp(1, questionCountLimit).toInt();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Practice Mode Setup'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loadingSaved)
                  const LinearProgressIndicator()
                else if (_savedSession != null) ...[
                  Card(
                    color: theme.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.pause_circle_outline,
                                  color: theme.colorScheme.onPrimaryContainer),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Resumable Practice Session',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'You have an incomplete practice session (${_savedSession!.answers.length}/${_savedSession!.total} answered).',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Resume Session'),
                                onPressed: questionProvider.isLoading
                                    ? null
                                    : _resumeSavedSession,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              TextButton(
                                onPressed: () async {
                                  QuickAlert.show(
                                    context: context,
                                    type: QuickAlertType.confirm,
                                    title: 'Discard Session?',
                                    text:
                                        'Are you sure you want to discard your saved progress?',
                                    confirmBtnText: 'Yes, Discard',
                                    cancelBtnText: 'Cancel',
                                    confirmBtnColor: Colors.red,
                                    onConfirmBtnTap: () async {
                                      Navigator.pop(context); // Close dialog
                                      final uid =
                                          context.read<AuthProvider>().user?.id;
                                      if (uid != null) {
                                        await LocalStorageService.instance
                                            .clearExamSession(uid);
                                        setState(() => _savedSession = null);
                                      }
                                    },
                                  );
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
                  'Customize Your Practice',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Select subject area and number of questions to practice.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.hintColor),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Category Selector
                if (questionProvider.isLoading) const LinearProgressIndicator(),
                if (questionProvider.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    questionProvider.errorMessage!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  TextButton.icon(
                    onPressed: () => questionProvider.loadAllQuestions(
                      activeOnly: false,
                    ),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry loading questions'),
                  ),
                ],
                DropdownButtonFormField<String?>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Category',
                    prefixIcon: Icon(Icons.category_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Categories'),
                    ),
                    ...categories.map((category) => DropdownMenuItem<String?>(
                          value: category,
                          child: Text(category),
                        )),
                  ],
                  onChanged: (val) => setState(() {
                    _selectedCategory = val;
                    _selectedSubcategory = null;
                    _questionCount = _questionCount
                        .clamp(1, _questionCountLimit(questionProvider, val, null))
                        .toInt();
                  }),
                ),
                if (subcategories.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String?>(
                    key: ValueKey('subcategory_dropdown_${_selectedCategory}_$_selectedSubcategory'),
                    initialValue: subcategories.contains(_selectedSubcategory)
                        ? _selectedSubcategory
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select Subcategory',
                      prefixIcon: Icon(Icons.subdirectory_arrow_right_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Subcategories'),
                      ),
                      ...subcategories.map((sub) => DropdownMenuItem<String?>(
                            value: sub,
                            child: Text(sub),
                          )),
                    ],
                    onChanged: (val) => setState(() {
                      _selectedSubcategory = val;
                      _questionCount = _questionCount
                          .clamp(
                              1,
                              _questionCountLimit(
                                  questionProvider, _selectedCategory, val))
                          .toInt();
                    }),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),

                // Question Count Slider
                Text(
                  'Number of Questions: $displayedQuestionCount'
                  '${questionProvider.isLoading ? '' : ' (up to $availableQuestionCount available)'}',
                  style: theme.textTheme.titleMedium,
                ),
                Slider(
                  value: displayedQuestionCount.toDouble(),
                  min: 1,
                  max: questionCountLimit.toDouble(),
                  divisions:
                      questionCountLimit > 1 ? questionCountLimit - 1 : null,
                  label: '$displayedQuestionCount Questions',
                  onChanged: (val) => setState(
                    () => _questionCount = val.round(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Shuffle Switch
                SwitchListTile(
                  title: const Text('Randomize Question Order'),
                  value: _shuffle,
                  onChanged: (val) => setState(() => _shuffle = val),
                ),
                const SizedBox(height: AppSpacing.xl),

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: _startingPractice
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    _startingPractice
                        ? 'Loading Questions...'
                        : 'Start Practice Session',
                    style: const TextStyle(fontSize: 16),
                  ),
                  onPressed: (_startingPractice || availableQuestionCount == 0)
                      ? null
                      : _startPractice,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
