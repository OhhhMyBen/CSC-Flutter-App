import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../providers/category_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/question_import_export_service.dart';

class QuestionImportScreen extends StatefulWidget {
  const QuestionImportScreen({super.key});

  @override
  State<QuestionImportScreen> createState() => _QuestionImportScreenState();
}

class _QuestionImportScreenState extends State<QuestionImportScreen> {
  final _jsonController = TextEditingController();
  String? _selectedDefaultCategory;
  String? _pickedFileName;
  QuestionImportResult? _previewResult;
  bool _isParsing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories(activeOnly: false);
    });
  }

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  Future<void> _pickJsonFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'txt'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        String content = '';
        if (file.bytes != null) {
          content = utf8.decode(file.bytes!);
        } else if (file.path != null) {
          final fileObj = File(file.path!);
          content = await fileObj.readAsString();
        }

        if (content.isNotEmpty) {
          setState(() {
            _pickedFileName = file.name;
            _jsonController.text = content;
          });
          _parseAndPreview();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to read file: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _parseAndPreview() {
    final text = _jsonController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please paste JSON text or select a file first.')),
      );
      return;
    }

    setState(() {
      _isParsing = true;
    });

    final result = QuestionImportExportService.parseJson(
      text,
      defaultCategory: _selectedDefaultCategory,
    );

    setState(() {
      _previewResult = result;
      _isParsing = false;
    });
  }

  Future<void> _confirmImport() async {
    final result = _previewResult;
    if (result == null || result.validQuestions.isEmpty) return;

    final provider = context.read<QuestionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    final success = await provider.importQuestions(result.validQuestions);
    if (success) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Successfully imported ${result.validQuestions.length} questions!',
          ),
        ),
      );
      nav.pop();
    } else if (provider.errorMessage != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage!),
          backgroundColor: errorColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _previewResult;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Questions from JSON'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1. Select JSON File or Paste Text',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Consumer<CategoryProvider>(
                      builder: (context, catProvider, child) {
                        final categories = catProvider.categories;
                        return DropdownButtonFormField<String>(
                          initialValue: _selectedDefaultCategory,
                          decoration: const InputDecoration(
                            labelText: 'Default Fallback Category (Optional)',
                            hintText: 'Use when item JSON lacks category field',
                          ),
                          items: categories.map((c) {
                            return DropdownMenuItem<String>(
                              value: c.name,
                              child: Text(c.name),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() => _selectedDefaultCategory = val);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickJsonFile,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: Text(
                              _pickedFileName != null
                                  ? 'Selected: $_pickedFileName'
                                  : 'Choose .JSON File',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _jsonController,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        labelText: 'Or Paste JSON Content Here',
                        hintText: '[\n  {\n    "id": "GI001",\n    "category": "General Information",\n    "question": "...",\n    "choices": {"A": "..", "B": "..", "C": "..", "D": ".."}, \n    "correctAnswer": "B"\n  }\n]',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isParsing ? null : _parseAndPreview,
                        icon: _isParsing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.analytics_outlined),
                        label: const Text('Validate & Preview Schema'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (result != null) ...[
              Builder(
                builder: (context) {
                  final errorColor = Theme.of(context).colorScheme.error;
                  final successColor = AppColors.correct(context);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        color: result.hasErrors
                            ? errorColor.withAlpha(20)
                            : successColor.withAlpha(20),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    result.hasErrors ? Icons.warning : Icons.check_circle,
                                    color: result.hasErrors
                                        ? errorColor
                                        : successColor,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    'Validation Summary',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ),
                              const Divider(),
                              Text('Total Items Found: ${result.totalProcessed}'),
                              Text(
                                'Valid Questions Ready: ${result.validQuestions.length}',
                                style: TextStyle(
                                  color: successColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (result.hasErrors)
                                Text(
                                  'Invalid / Error Items: ${result.errors.length}',
                                  style: TextStyle(
                                    color: errorColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (result.hasErrors) ...[
                        Text(
                          'Validation Errors',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: errorColor,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: result.errors.length,
                          itemBuilder: (context, index) {
                            final err = result.errors[index];
                            return Card(
                              color: errorColor.withAlpha(15),
                              child: ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 12,
                                  backgroundColor: errorColor,
                                  child: Text(
                                    '${err.index}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                title: Text('ID: ${err.questionId}'),
                                subtitle: Text(err.message),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ],
                  );
                },
              ),
              if (result.validQuestions.isNotEmpty) ...[
                Text(
                  'Valid Questions Preview (${result.validQuestions.length})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: result.validQuestions.length.clamp(0, 10),
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final q = result.validQuestions[index];
                    return Card(
                      child: ListTile(
                        dense: true,
                        title: Text(
                          '[${q.category}] ${q.id}: ${q.question}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'Correct: ${q.correctAnswer} | Choices: ${q.choices.keys.join(", ")} | Diff: ${q.difficulty}',
                        ),
                      ),
                    );
                  },
                ),
                if (result.validQuestions.length > 10)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Text(
                      '...and ${result.validQuestions.length - 10} more items.',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Consumer<QuestionProvider>(
                  builder: (context, provider, child) {
                    return SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: provider.isSaving ? null : _confirmImport,
                        icon: provider.isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.file_download_done),
                        label: Text(
                          'Import ${result.validQuestions.length} Valid Questions to Database',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
