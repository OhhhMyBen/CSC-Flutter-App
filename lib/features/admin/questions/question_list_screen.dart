import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quickalert/quickalert.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/content_status.dart';
import '../../../models/question_model.dart';
import '../../../providers/category_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/local_storage_service.dart';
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
  Set<String> _bookmarkedIds = <String>{};
  bool _bookmarkedOnly = false;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories(activeOnly: false);
      context.read<QuestionProvider>().loadAllQuestions(activeOnly: false);
    });
  }

  void _loadBookmarks() {
    try {
      _bookmarkedIds = LocalStorageService.instance.getBookmarkedQuestionIds();
    } catch (_) {
      _bookmarkedIds = <String>{};
    }
  }

  Future<void> _toggleBookmark(String questionId) async {
    try {
      final updated =
          await LocalStorageService.instance.toggleBookmarkedQuestion(questionId);
      if (mounted) {
        setState(() => _bookmarkedIds = updated);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          final next = Set<String>.from(_bookmarkedIds);
          if (!next.add(questionId)) next.remove(questionId);
          _bookmarkedIds = next;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<bool> _confirmAndDelete(QuestionModel question) async {
    final provider = context.read<QuestionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    var confirmed = false;
    await QuickAlert.show(
      context: context,
      type: QuickAlertType.confirm,
      title: 'Delete Question?',
      text: 'Are you sure you want to delete question "${question.id}"?',
      confirmBtnText: 'Yes, Delete',
      cancelBtnText: 'Cancel',
      confirmBtnColor: errorColor,
      onConfirmBtnTap: () {
        confirmed = true;
        Navigator.of(context).pop();
      },
      onCancelBtnTap: () {
        confirmed = false;
        Navigator.of(context).pop();
      },
    );

    if (!confirmed || !mounted) return false;

    final success =
        await provider.deleteQuestion(question.category, question.id);
    if (!mounted) return success;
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
    return success;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Question Bank & CRUD'),
        actions: [
          IconButton(
            icon: Icon(
              _bookmarkedOnly ? Icons.bookmark : Icons.bookmark_border,
              color: _bookmarkedOnly ? Colors.amber.shade700 : null,
            ),
            tooltip:
                _bookmarkedOnly ? 'Show All Questions' : 'Show Bookmarked Only',
            onPressed: () => setState(() => _bookmarkedOnly = !_bookmarkedOnly),
          ),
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

                final visibleQuestions = _bookmarkedOnly
                    ? provider.questions
                        .where((q) => _bookmarkedIds.contains(q.id))
                        .toList()
                    : provider.questions;

                if (visibleQuestions.isEmpty) {
                  return EmptyState(
                    icon: _bookmarkedOnly
                        ? Icons.bookmark_border
                        : Icons.quiz_outlined,
                    message: _bookmarkedOnly
                        ? 'No bookmarked questions match the current filter.'
                        : 'No questions match the current filter.',
                    action: _bookmarkedOnly
                        ? FilledButton(
                            onPressed: () =>
                                setState(() => _bookmarkedOnly = false),
                            child: const Text('Show All Questions'),
                          )
                        : FilledButton.icon(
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
                  itemCount: visibleQuestions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final question = visibleQuestions[index];
                    final theme = Theme.of(context);
                    final primaryColor = theme.colorScheme.primary;
                    final errorColor = theme.colorScheme.error;
                    final successColor = AppColors.correct(context);
                    final warningColor = AppColors.warning(context);
                    final disabledColor = theme.disabledColor;
                    final isBookmarked = _bookmarkedIds.contains(question.id);

                    return Dismissible(
                      key: ValueKey('${question.category}_${question.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: errorColor,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusLg),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.onError,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Delete',
                              style: TextStyle(
                                color: theme.colorScheme.onError,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      confirmDismiss: (_) => _confirmAndDelete(question),
                      child: Card(
                        child: ListTile(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => QuestionFormScreen(
                                  question: question,
                                ),
                              ),
                            );
                          },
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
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
                          trailing: IconButton(
                            icon: Icon(
                              isBookmarked
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              color: isBookmarked ? Colors.amber.shade700 : null,
                            ),
                            tooltip:
                                isBookmarked ? 'Remove bookmark' : 'Bookmark',
                            onPressed: () => _toggleBookmark(question.id),
                          ),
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
