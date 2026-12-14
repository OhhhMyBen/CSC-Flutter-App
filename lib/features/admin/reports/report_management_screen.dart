import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/question_model.dart';
import '../../../models/question_report_model.dart';
import '../../../providers/question_provider.dart';
import '../../../services/firebase_database_service.dart';
import '../questions/question_form_screen.dart';

/// Admin screen for reviewing and resolving reported question issues.
class ReportManagementScreen extends StatefulWidget {
  const ReportManagementScreen({super.key});

  @override
  State<ReportManagementScreen> createState() => _ReportManagementScreenState();
}

class _ReportManagementScreenState extends State<ReportManagementScreen> {
  bool _loading = true;
  List<QuestionReportModel> _reports = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _loading = true);
    try {
      final db = context.read<FirebaseDatabaseService>();
      final map = await db.getMap(FirebasePaths.questionReports);
      final List<QuestionReportModel> list = [];

      if (map != null) {
        map.forEach((id, val) {
          final item = toStringMap(val);
          list.add(QuestionReportModel.fromMap(item, id: id));
        });
      }

      setState(() {
        _reports = list;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _updateReportStatus(QuestionReportModel report, ReportStatus status) async {
    try {
      final db = context.read<FirebaseDatabaseService>();
      await db.update({
        '${FirebasePaths.report(report.id)}/status': status.value,
        '${FirebasePaths.report(report.id)}/reviewedAt': DateTime.now().toUtc().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report status updated to ${status.name}')),
        );
        _loadReports();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<bool> _confirmDelete(QuestionReportModel report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Report?'),
        content: Text(
          'Are you sure you want to delete the report for "${report.questionId}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _deleteReport(QuestionReportModel report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final db = context.read<FirebaseDatabaseService>();
      await db.remove(FirebasePaths.report(report.id));
      if (mounted) {
        setState(() {
          _reports.removeWhere((r) => r.id == report.id);
        });
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Deleted report for ${report.questionId}')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to delete report: $e'),
          backgroundColor: Colors.red,
        ),
      );
      if (mounted) _loadReports();
    }
  }

  void _editReportedQuestion(QuestionReportModel report) {
    final questionProvider = context.read<QuestionProvider>();
    final QuestionModel? question = questionProvider.questions
        .where((q) => q.id == report.questionId)
        .firstOrNull;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuestionFormScreen(question: question),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Reported Questions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReports,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _reports.isEmpty
                ? const Center(child: Text('No question reports submitted.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: _reports.length,
                    itemBuilder: (context, index) {
                      final report = _reports[index];
                      Color statusColor = Colors.orange;
                      if (report.status == ReportStatus.resolved) statusColor = Colors.green;
                      if (report.status == ReportStatus.rejected) statusColor = Colors.red;

                      return Dismissible(
                        key: ValueKey(report.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          alignment: Alignment.centerRight,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Delete',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.delete_outline, color: Colors.white),
                            ],
                          ),
                        ),
                        confirmDismiss: (_) => _confirmDelete(report),
                        onDismissed: (_) => _deleteReport(report),
                        child: Card(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(report.type.value),
                                      backgroundColor: Colors.amber.shade100,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                          report.status.name.toUpperCase()),
                                      backgroundColor:
                                          statusColor.withValues(alpha: 0.15),
                                      labelStyle: TextStyle(
                                        color: statusColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const Spacer(),
                                    PopupMenuButton<ReportStatus>(
                                      onSelected: (status) =>
                                          _updateReportStatus(report, status),
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: ReportStatus.pending,
                                            child: Text('Pending')),
                                        PopupMenuItem(
                                            value: ReportStatus.reviewing,
                                            child: Text('Reviewing')),
                                        PopupMenuItem(
                                            value: ReportStatus.resolved,
                                            child: Text('Resolved')),
                                        PopupMenuItem(
                                            value: ReportStatus.rejected,
                                            child: Text('Rejected')),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Question ID: ${report.questionId} (${report.category})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text('Message: "${report.message}"'),
                                const SizedBox(height: AppSpacing.sm),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      visualDensity: VisualDensity.compact),
                                  icon: const Icon(Icons.edit_note, size: 18),
                                  label: const Text('Edit Question in Form'),
                                  onPressed: () =>
                                      _editReportedQuestion(report),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
