import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/exam_result_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/firebase_database_service.dart';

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
    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null) {
      setState(() => _loading = false);
      return;
    }

    try {
      final db = context.read<FirebaseDatabaseService>();
      final rootMap = await db.getMap(FirebasePaths.examResults);
      final List<ExamResultModel> list = [];

      if (rootMap != null) {
        rootMap.forEach((id, val) {
          final item = toStringMap(val);
          final result = ExamResultModel.fromMap(item, id: id);
          if (result.userId == uid) {
            list.add(result);
          }
        });
      }

      list.sort((a, b) => b.completedAt.compareTo(a.completedAt));

      setState(() {
        _results = list;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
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

  Map<String, List<ExamResultModel>> get _byCategory {
    final Map<String, List<ExamResultModel>> grouped = {};
    for (final r in _results) {
      grouped.putIfAbsent(r.category, () => []).add(r);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final readiness = _estimatedReadinessProbability;

    Color readinessColor = Colors.red;
    String readinessLabel = 'Low Preparedness';
    if (readiness >= 80.0) {
      readinessColor = Colors.green;
      readinessLabel = 'High CSC Readiness!';
    } else if (readiness >= 65.0) {
      readinessColor = Colors.orange;
      readinessLabel = 'Moderate Preparedness';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Performance & Readiness Analytics'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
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
                      Text('Category Accuracy Breakdown', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      ..._byCategory.entries.map((entry) {
                        final catName = entry.key;
                        final catResults = entry.value;
                        int totalC = 0;
                        int totalQ = 0;
                        for (final r in catResults) {
                          totalC += r.correctAnswers;
                          totalQ += r.totalQuestions;
                        }
                        final acc = totalQ > 0 ? (totalC / totalQ) * 100.0 : 0.0;

                        return Card(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(catName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text('${acc.toStringAsFixed(1)}%'),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: acc / 100.0,
                                  color: acc >= 80 ? Colors.green : (acc >= 60 ? Colors.orange : Colors.red),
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
                          return Card(
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: passed ? Colors.green.shade100 : Colors.red.shade100,
                                child: Icon(
                                  passed ? Icons.check : Icons.close,
                                  color: passed ? Colors.green.shade800 : Colors.red.shade800,
                                ),
                              ),
                              title: Text('${r.category} (${r.mode.label})'),
                              subtitle: Text('Score: ${r.correctAnswers}/${r.totalQuestions} • ${r.completedAt.toLocal().toString().split('.').first}'),
                              trailing: Text(
                                '${r.accuracy.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: passed ? Colors.green : Colors.red,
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
