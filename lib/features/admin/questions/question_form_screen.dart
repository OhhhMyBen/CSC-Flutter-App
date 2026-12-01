import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/app_constants.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/validators/validators.dart';
import '../../../models/content_status.dart';
import '../../../models/question_model.dart';
import '../../../providers/category_provider.dart';
import '../../../providers/question_provider.dart';

class QuestionFormScreen extends StatefulWidget {
  const QuestionFormScreen({super.key, this.question});

  final QuestionModel? question;

  @override
  State<QuestionFormScreen> createState() => _QuestionFormScreenState();
}

class _QuestionFormScreenState extends State<QuestionFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late String _id;
  late TextEditingController _categoryController;
  late TextEditingController _subcategoryController;
  late TextEditingController _questionController;
  late TextEditingController _choiceAController;
  late TextEditingController _choiceBController;
  late TextEditingController _choiceCController;
  late TextEditingController _choiceDController;
  late TextEditingController _explanationController;
  late TextEditingController _keywordsController;

  late String _difficulty;
  late String _correctAnswer;
  late ContentStatus _status;

  bool get _isEditing => widget.question != null;

  @override
  void initState() {
    super.initState();
    final q = widget.question;
    _id = q?.id ?? IdGenerator.questionId();
    _categoryController = TextEditingController(text: q?.category ?? '');
    _subcategoryController = TextEditingController(text: q?.subcategory ?? '');
    _questionController = TextEditingController(text: q?.question ?? '');
    _choiceAController = TextEditingController(text: q?.choices['A'] ?? '');
    _choiceBController = TextEditingController(text: q?.choices['B'] ?? '');
    _choiceCController = TextEditingController(text: q?.choices['C'] ?? '');
    _choiceDController = TextEditingController(text: q?.choices['D'] ?? '');
    _explanationController = TextEditingController(text: q?.explanation ?? '');
    _keywordsController = TextEditingController(text: q?.keywords.join(', ') ?? '');

    _difficulty = q?.difficulty.isNotEmpty == true ? q!.difficulty : 'medium';
    _correctAnswer = q?.correctAnswer.isNotEmpty == true ? q!.correctAnswer : 'A';
    _status = q?.status ?? ContentStatus.active;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories(activeOnly: false);
    });
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _subcategoryController.dispose();
    _questionController.dispose();
    _choiceAController.dispose();
    _choiceBController.dispose();
    _choiceCController.dispose();
    _choiceDController.dispose();
    _explanationController.dispose();
    _keywordsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final choices = <String, String>{
      'A': _choiceAController.text.trim(),
      'B': _choiceBController.text.trim(),
      'C': _choiceCController.text.trim(),
      'D': _choiceDController.text.trim(),
    };

    final keywordsList = _keywordsController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final model = QuestionModel(
      id: _id,
      category: _categoryController.text.trim(),
      subcategory: _subcategoryController.text.trim(),
      difficulty: _difficulty,
      question: _questionController.text.trim(),
      choices: choices,
      correctAnswer: _correctAnswer,
      explanation: _explanationController.text.trim(),
      keywords: keywordsList,
      status: _status,
      createdAt: widget.question?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final provider = context.read<QuestionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    final success = await provider.saveQuestion(
      model,
      previousCategory: widget.question?.category,
    );

    if (success) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEditing ? 'Question updated.' : 'Question created successfully.',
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Question' : 'Add New Question'),
        actions: [
          Consumer<QuestionProvider>(
            builder: (context, provider, child) {
              return TextButton.icon(
                onPressed: provider.isSaving ? null : _submit,
                icon: provider.isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: const Text('Save'),
              );
            },
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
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
                        'Category & Metadata',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Consumer<CategoryProvider>(
                        builder: (context, catProvider, child) {
                          final categories = catProvider.categories;
                          return DropdownButtonFormField<String>(
                            initialValue: categories.any((c) => c.name == _categoryController.text)
                                ? _categoryController.text
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              hintText: 'Select or type category',
                            ),
                            items: categories.map((cat) {
                              return DropdownMenuItem<String>(
                                value: cat.name,
                                child: Text(cat.name),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _categoryController.text = val;
                                });
                              }
                            },
                            validator: (_) => Validators.categoryName(_categoryController.text),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _categoryController,
                        decoration: const InputDecoration(
                          labelText: 'Category Name (or custom)',
                          hintText: 'General Information, Numerical, etc.',
                        ),
                        validator: Validators.categoryName,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _subcategoryController,
                        decoration: const InputDecoration(
                          labelText: 'Subcategory / Topic (Optional)',
                          hintText: 'e.g. Philippine Constitution, Word Problems',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<String>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(labelText: 'Difficulty Level'),
                        items: AppConstants.difficulties.map((d) {
                          return DropdownMenuItem<String>(
                            value: d,
                            child: Text(d.toUpperCase()),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _difficulty = val);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Question Text & Choices',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _questionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Question Prompt',
                          hintText: 'Enter the full question statement...',
                        ),
                        validator: Validators.questionText,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Multiple Choice Options',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _choiceAController,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.looks_one),
                          labelText: 'Choice A',
                        ),
                        validator: (v) => Validators.choice(v, 'A'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _choiceBController,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.looks_two),
                          labelText: 'Choice B',
                        ),
                        validator: (v) => Validators.choice(v, 'B'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _choiceCController,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.looks_3),
                          labelText: 'Choice C',
                        ),
                        validator: (v) => Validators.choice(v, 'C'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _choiceDController,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.looks_4),
                          labelText: 'Choice D',
                        ),
                        validator: (v) => Validators.choice(v, 'D'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Select Correct Answer',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'A', label: Text('A')),
                          ButtonSegment(value: 'B', label: Text('B')),
                          ButtonSegment(value: 'C', label: Text('C')),
                          ButtonSegment(value: 'D', label: Text('D')),
                        ],
                        selected: {_correctAnswer},
                        onSelectionChanged: (selected) {
                          setState(() {
                            _correctAnswer = selected.first;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Explanation & Review Aids',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _explanationController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Detailed Explanation',
                          hintText: 'Why is this choice correct?',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _keywordsController,
                        decoration: const InputDecoration(
                          labelText: 'Keywords / Concepts (comma-separated)',
                          hintText: 'e.g. Due Process, Article III, Constitution',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          const Text('Status:'),
                          const SizedBox(width: AppSpacing.md),
                          ChoiceChip(
                            label: const Text('Active'),
                            selected: _status == ContentStatus.active,
                            onSelected: (selected) {
                              if (selected) setState(() => _status = ContentStatus.active);
                            },
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          ChoiceChip(
                            label: const Text('Inactive'),
                            selected: _status == ContentStatus.inactive,
                            onSelected: (selected) {
                              if (selected) setState(() => _status = ContentStatus.inactive);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.save),
                  label: Text(_isEditing ? 'Update Question' : 'Create Question'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
