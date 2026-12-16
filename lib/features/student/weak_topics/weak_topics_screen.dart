import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/weak_topic_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../../../widgets/skeleton_card.dart';
import '../practice/practice_session_screen.dart';

/// Screen listing weak topics and high-error questions for targeted spaced-repetition practice.
class WeakTopicsScreen extends StatefulWidget {
  const WeakTopicsScreen({super.key});

  @override
  State<WeakTopicsScreen> createState() => _WeakTopicsScreenState();
}

class _WeakTopicsScreenState extends State<WeakTopicsScreen> {
  bool _loading = true;
  List<WeakTopicModel> _weakTopics = [];

  @override
  void initState() {
    super.initState();
    _loadWeakTopics();
  }

  Future<void> _loadWeakTopics() async {
    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null) {
      setState(() => _loading = false);
      return;
    }

    try {
      final db = context.read<FirebaseDatabaseService>();
      final map = await db.getMap(FirebasePaths.weakTopicsOf(uid));
      final List<WeakTopicModel> list = [];

      if (map != null) {
        map.forEach((qId, val) {
          final itemMap = toStringMap(val);
          list.add(WeakTopicModel.fromMap(itemMap, id: qId));
        });
      }

      setState(() {
        _weakTopics = list;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _startWeakTopicPractice() async {
    if (_weakTopics.isEmpty) return;

    final questionProvider = context.read<QuestionProvider>();
    if (questionProvider.allQuestionsByCategory.isEmpty) {
      await questionProvider.loadAllQuestions(activeOnly: false);
      if (!mounted) return;
    }

    final unmastered = _weakTopics.where((w) => !w.mastered).toList();
    final targetIds = (unmastered.isNotEmpty ? unmastered : _weakTopics)
        .map((w) => w.questionId)
        .toSet();
    final allQuestions = questionProvider.allQuestionsByCategory.values
        .expand((list) => list)
        .toList();
    final questionsToPractice =
        allQuestions.where((q) => targetIds.contains(q.id)).toList();

    if (questionsToPractice.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No question records found matching your weak topics.'),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PracticeSessionScreen(
          questions: questionsToPractice,
          category: 'Weak Topics Review',
        ),
      ),
    );
    if (mounted) {
      await _loadWeakTopics();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unmasteredCount = _weakTopics.where((w) => !w.mastered).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weak Topics & Spaced Repetition'),
      ),
      body: SafeArea(
        child: _loading
            ? const SkeletonList(count: 5)
            : _weakTopics.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.thumb_up_alt_outlined, size: 64, color: Colors.green.shade400),
                          const SizedBox(height: AppSpacing.md),
                          Text('No Weak Topics!', style: theme.textTheme.headlineSmall),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Great job! You have no questions flagged with high error rates.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Builder(
                            builder: (context) {
                              final warningColor = AppColors.warning(context);
                              final scheme = theme.colorScheme;
                              return Card(
                                color: warningColor.withValues(alpha: 0.14),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppSpacing.radiusMd),
                                  side: BorderSide(
                                    color: warningColor.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.psychology,
                                        color: warningColor,
                                        size: 36,
                                      ),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$unmasteredCount Target Question(s)',
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: warningColor,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Questions answered incorrectly in practice or exams are automatically added here.',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: scheme.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              backgroundColor: Colors.deepOrange,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.school),
                            label: const Text('Practice Weak Topics Now', style: TextStyle(fontSize: 16)),
                            onPressed: _startWeakTopicPractice,
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          Text('Question Error History', style: theme.textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.sm),

                          ..._weakTopics.map((topic) {
                            return Card(
                              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: ListTile(
                                leading: Builder(
                                  builder: (context) {
                                    final badgeColor = topic.mastered
                                        ? AppColors.correct(context)
                                        : AppColors.wrong(context);
                                    return CircleAvatar(
                                      backgroundColor:
                                          badgeColor.withValues(alpha: 0.16),
                                      child: Icon(
                                        topic.mastered
                                            ? Icons.check
                                            : Icons.warning_amber,
                                        color: badgeColor,
                                      ),
                                    );
                                  },
                                ),
                                title: Text(
                                  'Category: ${topic.category}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'Wrong: ${topic.wrongCount} times  •  Correct: ${topic.correctCount} times\nStreak: ${topic.consecutiveCorrect}/3 for mastery',
                                ),
                                trailing: Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(topic.mastered ? 'MASTERED' : 'NEEDS PRACTICE'),
                                  backgroundColor: topic.mastered ? Colors.green.shade50 : Colors.orange.shade50,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
