import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../models/question_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/question_provider.dart';
import '../../../services/bookmark_service.dart';
import '../../../services/firebase_database_service.dart';
import '../../../services/local_storage_service.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_widget.dart';
import '../practice/practice_session_screen.dart';

/// Displays all questions bookmarked by the user, with option to practice or remove.
class BookmarkedQuestionsScreen extends StatefulWidget {
  const BookmarkedQuestionsScreen({super.key});

  @override
  State<BookmarkedQuestionsScreen> createState() =>
      _BookmarkedQuestionsScreenState();
}

class _BookmarkedQuestionsScreenState extends State<BookmarkedQuestionsScreen> {
  Set<String> _bookmarkedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadBookmarkedIds();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<QuestionProvider>();
      if (provider.allQuestionsByCategory.isEmpty) {
        provider.loadAllQuestions(activeOnly: false);
      }
    });
  }

  void _loadBookmarkedIds() {
    try {
      _bookmarkedIds = LocalStorageService.instance.getBookmarkedQuestionIds();
    } catch (_) {
      _bookmarkedIds = <String>{};
    }
  }

  Future<void> _removeBookmark(String questionId) async {
    String? uid;
    FirebaseDatabaseService? db;
    try {
      uid = context.read<AuthProvider>().user?.id;
    } catch (_) {}
    try {
      db = context.read<FirebaseDatabaseService>();
    } catch (_) {}

    final updated = await BookmarkService.instance.toggleBookmark(
      questionId,
      uid: uid,
      db: db,
    );
    if (mounted) {
      setState(() => _bookmarkedIds = updated);
    }
  }

  void _practiceBookmarked(List<QuestionModel> questions) async {
    if (questions.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PracticeSessionScreen(
          questions: questions,
          category: 'Bookmarked Questions',
        ),
      ),
    );
    if (mounted) {
      setState(_loadBookmarkedIds);
    }
  }

  void _showQuestionDetail(QuestionModel q) {
    final theme = Theme.of(context);
    final correctColor = AppColors.correct(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          q.category + (q.subcategory.isNotEmpty ? ' • ${q.subcategory}' : ''),
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                q.question,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ...q.orderedChoiceKeys.map((key) {
                final isCorrect = key.toUpperCase() == q.correctAnswer.toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isCorrect ? Icons.check_circle : Icons.circle_outlined,
                        size: 18,
                        color: isCorrect ? correctColor : theme.hintColor,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          q.choices[key] ?? '',
                          style: TextStyle(
                            fontWeight:
                                isCorrect ? FontWeight.bold : FontWeight.normal,
                            color: isCorrect ? correctColor : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (q.explanation.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Explanation',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(q.explanation),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _removeBookmark(q.id);
            },
            child: const Text('Remove Bookmark'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final questionProvider = context.watch<QuestionProvider>();
    final allQuestions = questionProvider.allQuestionsByCategory.values
        .expand((list) => list)
        .toList();
    final bookmarkedQuestions =
        allQuestions.where((q) => _bookmarkedIds.contains(q.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarked Questions'),
      ),
      body: SafeArea(
        child: questionProvider.isLoading && allQuestions.isEmpty
            ? const LoadingWidget(message: 'Loading bookmarked questions...')
            : bookmarkedQuestions.isEmpty
                ? const EmptyState(
                    icon: Icons.bookmark_border,
                    message:
                        'No bookmarked questions yet.\nTap the bookmark icon during practice or in the Question Bank to save questions here.',
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${bookmarkedQuestions.length} saved question${bookmarkedQuestions.length == 1 ? '' : 's'}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            FilledButton.icon(
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Practice All'),
                              onPressed: () =>
                                  _practiceBookmarked(bookmarkedQuestions),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            0,
                            AppSpacing.md,
                            AppSpacing.md,
                          ),
                          itemCount: bookmarkedQuestions.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final q = bookmarkedQuestions[index];
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      Colors.amber.withValues(alpha: 0.18),
                                  child: Icon(
                                    Icons.bookmark,
                                    color: Colors.amber.shade800,
                                  ),
                                ),
                                title: Text(
                                  q.question,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  q.subcategory.isNotEmpty
                                      ? '${q.category} • ${q.subcategory}'
                                      : q.category,
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove bookmark',
                                  icon: Icon(
                                    Icons.bookmark_remove_outlined,
                                    color: theme.colorScheme.error,
                                  ),
                                  onPressed: () => _removeBookmark(q.id),
                                ),
                                onTap: () => _showQuestionDetail(q),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
