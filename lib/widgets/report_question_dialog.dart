import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/constants/firebase_paths.dart';
import '../app/theme/app_spacing.dart';
import '../core/utils/id_generator.dart';
import '../models/question_report_model.dart';
import '../providers/auth_provider.dart';
import '../services/firebase_database_service.dart';

/// Modal dialog for reporting a problematic question.
class ReportQuestionDialog extends StatefulWidget {
  const ReportQuestionDialog({
    super.key,
    required this.questionId,
    required this.category,
  });

  final String questionId;
  final String category;

  static Future<void> show(
    BuildContext context, {
    required String questionId,
    required String category,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ReportQuestionDialog(
        questionId: questionId,
        category: category,
      ),
    );
  }

  @override
  State<ReportQuestionDialog> createState() => _ReportQuestionDialogState();
}

class _ReportQuestionDialogState extends State<ReportQuestionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  ReportType _selectedType = ReportType.incorrectAnswer;
  bool _submitting = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id ?? 'anonymous';

    setState(() => _submitting = true);

    try {
      final db = context.read<FirebaseDatabaseService>();
      final reportId = IdGenerator.uuid();
      final report = QuestionReportModel(
        id: reportId,
        questionId: widget.questionId,
        category: widget.category,
        userId: userId,
        type: _selectedType,
        message: _messageController.text.trim(),
        status: ReportStatus.pending,
        createdAt: DateTime.now().toUtc(),
      );

      await db.set(FirebasePaths.report(reportId), report.toMap());

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thank you! Question report submitted.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.report_problem_outlined, color: Colors.amber),
          SizedBox(width: AppSpacing.sm),
          Text('Report Question'),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Question ID: ${widget.questionId}',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<ReportType>(
                initialValue: _selectedType,
                decoration: const InputDecoration(
                  labelText: 'Issue Type',
                  border: OutlineInputBorder(),
                ),
                items: ReportType.values.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(type.value),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedType = val);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _messageController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Details / Explanation',
                  hintText: 'Describe what is wrong or needs correction...',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter a brief explanation.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submitReport,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit Report'),
        ),
      ],
    );
  }
}
