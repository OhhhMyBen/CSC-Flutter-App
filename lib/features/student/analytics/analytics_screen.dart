import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_history_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';

class _CategoryStat {
  int correct = 0;
  int total = 0;

  double get accuracy => total > 0 ? (correct / total) * 100.0 : 0.0;
}

/// Comprehensive Analytics & Exam Readiness Dashboard.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _loading = true;
  List<ExamResultModel> _results = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final db = context.read<FirebaseDatabaseService>();
      final questionProvider = context.read<QuestionProvider>();
      if (questionProvider.allQuestionsByCategory.isEmpty) {
        await questionProvider.loadAllQuestions(activeOnly: false);
      }

      final Map<String, ExamResultModel> byId = {};

      final rootMap = await db.getMap(FirebasePaths.examResults);
      if (rootMap != null) {
        rootMap.forEach((id, val) {
          final item = toStringMap(val);
          final result = ExamResultModel.fromMap(item, id: id);
          if (result.userId == uid) {
            byId[result.id] = result;
          }
        });
      }

      // Include legacy /history/{uid} practice sessions not yet in /examResults.
      final historyMap = await db.getMap('${FirebasePaths.history}/$uid');
      if (historyMap != null) {
        historyMap.forEach((id, val) {
          if (byId.containsKey(id)) return;
          final item = toStringMap(val);
          if (item.isEmpty) return;
          final hist = ExamSessionHistoryModel.fromMap(item, sessionId: id);
          final completedAt =
              DateTime.tryParse(hist.timestamp)?.toUtc() ?? DateTime.now().toUtc();
          final total = hist.totalQuestionsCount;
          final acc = total > 0 ? (hist.correctCount / total) * 100.0 : 0.0;
          final answers = <String, AnswerDetail>{
            for (final entry in hist.questionsTracked.entries)
              entry.key: AnswerDetail(
                selected: entry.value.userSelection,
                correct: entry.value.isCorrect,
              ),
          };
          byId[id] = ExamResultModel(
            id: id,
            userId: uid,
            mode: ExamMode.practice,
            category: hist.category,
            totalQuestions: total,
            correctAnswers: hist.correctCount,
            wrongAnswers: hist.wrongCount,
            unanswered: (total - hist.correctCount - hist.wrongCount)
                .clamp(0, total)
                .toInt(),
            accuracy: acc,
            startedAt: completedAt,
            completedAt: completedAt,
            timeUsedSeconds: 0,
            answers: answers,
          );
        });
      }

      final list = byId.values.toList()
        ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

      if (!mounted) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  double get _overallAccuracy {
    if (_results.isEmpty) return 0.0;
    int totalCorrect = 0;
    int totalQuestions = 0;
    for (final r in _results) {
      totalCorrect += r.correctAnswers;
      totalQuestions += r.totalQuestions;
    }
    return totalQuestions > 0 ? (totalCorrect / totalQuestions) * 100.0 : 0.0;
  }

  /// Calculates estimated CSC Passing Probability percentage.
  double get _estimatedReadinessProbability {
    if (_results.isEmpty) return 0.0;
    final accuracy = _overallAccuracy;
    final mockExams = _results.where((r) => r.mode == ExamMode.mock).toList();

    double mockScore = accuracy;
    if (mockExams.isNotEmpty) {
      final mockTotalAcc = mockExams.fold(0.0, (sum, r) => sum + r.accuracy);
      mockScore = mockTotalAcc / mockExams.length;
    }

    // Weighted blend: 60% Mock Exams, 40% Overall Practice Accuracy
    final blended = (mockScore * 0.6) + (accuracy * 0.4);
    return blended.clamp(0.0, 100.0);
  }

  Map<String, _CategoryStat> _computePerCategoryStats(
    Map<String, QuestionModel> questionById,
    Iterable<String> knownCategories,
  ) {
    final stats = <String, _CategoryStat>{
      for (final cat in knownCategories) cat: _CategoryStat(),
    };

    for (final r in _results) {
      if (r.answers.isNotEmpty) {
        bool mappedAny = false;
        for (final entry in r.answers.entries) {
          final q = questionById[entry.key];
          if (q != null && q.category.isNotEmpty) {
            mappedAny = true;
            final stat = stats.putIfAbsent(q.category, () => _CategoryStat());
            stat.total++;
            if (entry.value.correct) stat.correct++;
          }
        }
        if (mappedAny) continue;
      }

      if (r.category.isNotEmpty &&
          r.category != 'All Categories' &&
          r.category != 'Weak Topics Review' &&
          r.category != 'Bookmarked Questions') {
        final stat = stats.putIfAbsent(r.category, () => _CategoryStat());
        stat.correct += r.correctAnswers;
        stat.total += r.totalQuestions;
      }
    }

    return Map.fromEntries(
      stats.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final questionProvider = context.watch<QuestionProvider>();
    final questionById = <String, QuestionModel>{
      for (final q in questionProvider.allQuestionsByCategory.values
          .expand((list) => list))
        q.id: q,
    };
    final perCategory = _computePerCategoryStats(
      questionById,
      questionProvider.allQuestionsByCategory.keys,
    );
    final readiness = _estimatedReadinessProbability;

    Color readinessColor = AppColors.wrong(context);
    String readinessLabel = 'Low Preparedness';
    if (readiness >= 80.0) {
      readinessColor = AppColors.correct(context);
      readinessLabel = 'High CSC Readiness!';
    } else if (readiness >= 65.0) {
      readinessColor = AppColors.warning(context);
      readinessLabel = 'Moderate Preparedness';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Performance & Readiness Analytics'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loadHistory,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadHistory,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.md),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Estimated Readiness Banner Card
                      Card(
                        elevation: 3,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            children: [
                              Text(
                                'Estimated CSC Exam Readiness',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                '${readiness.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 48,
                                  fontWeight: FontWeight.bold,
                                  color: readinessColor,
                                ),
                              ),
                              Chip(
                                backgroundColor: readinessColor.withValues(alpha: 0.15),
                                label: Text(
                                  readinessLabel,
                                  style: TextStyle(
                                    color: readinessColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Based on ${_results.length} practice session(s) & mock exam results.',
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Overall Stats Summary Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Overall Performance Summary', style: theme.textTheme.titleMedium),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _buildMetric('Total Exams', '${_results.length}', Colors.blue),
                                  _buildMetric('Overall Accuracy', '${_overallAccuracy.toStringAsFixed(1)}%', readinessColor),
                                  _buildMetric(
                                    'Passed Exams',
                                    '${_results.where((r) => r.accuracy >= 80.0).length}',
                                    Colors.green,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Performance by Category
                      Text('Per-Category Performance', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      if (perCategory.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          child: Text('No category data available yet.'),
                        )
                      else
                        ...perCategory.entries.map((entry) {
                          final catName = entry.key;
                          final stat = entry.value;
                          final acc = stat.accuracy;
                          final barColor = stat.total == 0
                              ? theme.disabledColor
                              : acc >= 80
                                  ? AppColors.correct(context)
                                  : (acc >= 60
                                      ? AppColors.warning(context)
                                      : AppColors.wrong(context));

                          return Card(
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          catName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      Text(
                                        stat.total > 0
                                            ? '${stat.correct}/${stat.total} (${acc.toStringAsFixed(1)}%)'
                                            : 'No attempts yet',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: barColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  LinearProgressIndicator(
                                    value: stat.total > 0 ? acc / 100.0 : 0.0,
                                    color: barColor,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: AppSpacing.lg),

                      // Exam History List
                      Text('Past Exam History Log', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      if (_results.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Text('No recorded exam history yet. Complete a practice or mock exam to see history here.'),
                        )
                      else
                        ..._results.map((r) {
                          final passed = r.accuracy >= 80.0;
                          final statusColor = passed
                              ? AppColors.correct(context)
                              : AppColors.wrong(context);
                          return Card(
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    statusColor.withValues(alpha: 0.16),
                                child: Icon(
                                  passed ? Icons.check : Icons.close,
                                  color: statusColor,
                                ),
                              ),
                              title: Text('${r.category} (${r.mode.label})'),
                              subtitle: Text('Score: ${r.correctAnswers}/${r.totalQuestions} • ${r.completedAt.toLocal().toString().split('.').first}'),
                              trailing: Text(
                                '${r.accuracy.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                ),
              ),
      ),
    );
  }

  Widget _buildMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
