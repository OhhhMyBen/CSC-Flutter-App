import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/content_status.dart';
import '../../../models/question_model.dart';
import '../../../providers/category_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_widget.dart';
import 'question_form_screen.dart';
import 'question_import_screen.dart';

class QuestionListScreen extends StatefulWidget {
  const QuestionListScreen({super.key});

  @override
  State<QuestionListScreen> createState() => _QuestionListScreenState();
}

class _QuestionListScreenState extends State<QuestionListScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories(activeOnly: false);
      context.read<QuestionProvider>().loadAllQuestions(activeOnly: false);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _confirmDelete(QuestionModel question) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Question?'),
        content: Text('Are you sure you want to delete question "${question.id}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final provider = context.read<QuestionProvider>();
              final messenger = ScaffoldMessenger.of(context);
              final errorColor = Theme.of(context).colorScheme.error;
              nav.pop();

              final success =
                  await provider.deleteQuestion(question.category, question.id);
              if (success) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Question deleted.')),
                );
              } else if (provider.errorMessage != null) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(provider.errorMessage!),
                    backgroundColor: errorColor,
                  ),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Question Bank & CRUD'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Import JSON',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const QuestionImportScreen(),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const QuestionFormScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('New Question'),
      ),
      body: Column(
        children: [
          // Filter & Search Header Card
          Card(
            margin: const EdgeInsets.all(AppSpacing.sm),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search questions, ID, or keywords...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                context.read<QuestionProvider>().setSearchQuery('');
                              },
                            )
                          : null,
                    ),
                    onChanged: (val) {
                      context.read<QuestionProvider>().setSearchQuery(val);
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Consumer2<CategoryProvider, QuestionProvider>(
                    builder: (context, catProvider, qProvider, child) {
                      return Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: qProvider.selectedCategory,
                              decoration: const InputDecoration(
                                labelText: 'Category',
                                contentPadding: EdgeInsets.symmetric(horizontal: 8),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('All Categories'),
                                ),
                                ...catProvider.categories.map((c) {
                                  return DropdownMenuItem<String>(
                                    value: c.name,
                                    child: Text(
                                      c.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }),
                              ],
                              onChanged: (cat) {
                                qProvider.setSelectedCategory(cat);
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: qProvider.selectedDifficulty ?? 'all',
                              decoration: const InputDecoration(
                                labelText: 'Difficulty',
                                contentPadding: EdgeInsets.symmetric(horizontal: 8),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All')),
                                DropdownMenuItem(value: 'easy', child: Text('Easy')),
                                DropdownMenuItem(value: 'medium', child: Text('Medium')),
                                DropdownMenuItem(value: 'hard', child: Text('Hard')),
                              ],
                              onChanged: (diff) {
                                qProvider.setSelectedDifficulty(diff);
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          // Question List
          Expanded(
            child: Consumer<QuestionProvider>(
              builder: (context, provider, child) {
                if (provider.isLoading && provider.questions.isEmpty) {
                  return const LoadingWidget(message: 'Loading questions...');
                }

                if (provider.errorMessage != null && provider.questions.isEmpty) {
                  return EmptyState(
                    icon: Icons.error_outline,
                    message: provider.errorMessage!,
                    action: FilledButton(
                      onPressed: () => provider.loadAllQuestions(activeOnly: false),
                      child: const Text('Retry'),
                    ),
                  );
                }

                if (provider.questions.isEmpty) {
                  return EmptyState(
                    icon: Icons.quiz_outlined,
                    message: 'No questions match the current filter.',
                    action: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const QuestionFormScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Question'),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  itemCount: provider.questions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final question = provider.questions[index];
                    final theme = Theme.of(context);
                    final primaryColor = theme.colorScheme.primary;
                    final errorColor = theme.colorScheme.error;
                    final successColor = AppColors.correct(context);
                    final warningColor = AppColors.warning(context);
                    final disabledColor = theme.disabledColor;

                    return Card(
                      child: ListTile(
                        title: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: primaryColor.withAlpha(20),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                question.id,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                question.question,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text('Category: ${question.category}'),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                _buildBadge(
                                  question.difficulty.toUpperCase(),
                                  question.difficulty == 'easy'
                                      ? successColor
                                      : question.difficulty == 'hard'
                                          ? errorColor
                                          : warningColor,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                _buildBadge(
                                  'Ans: ${question.correctAnswer}',
                                  primaryColor,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                _buildBadge(
                                  question.status == ContentStatus.active
                                      ? 'Active'
                                      : 'Inactive',
                                  question.status == ContentStatus.active
                                      ? successColor
                                      : disabledColor,
                                ),
                              ],
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Edit',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => QuestionFormScreen(
                                      question: question,
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Delete',
                              onPressed: () => _confirmDelete(question),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withAlpha(100), width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
