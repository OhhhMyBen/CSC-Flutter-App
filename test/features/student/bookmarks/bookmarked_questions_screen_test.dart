import 'package:csc_app/app/theme/app_theme.dart';
import 'package:csc_app/features/student/bookmarks/bookmarked_questions_screen.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/providers/question_provider.dart';
import 'package:csc_app/repositories/question_repository.dart';
import 'package:csc_app/services/local_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeQuestionRepo implements QuestionRepository {
  final List<QuestionModel> items = [
    QuestionModel.fromMap({
      'id': 'GI000001',
      'category': 'General Information',
      'subcategory': 'Constitution',
      'question': 'Where does sovereignty reside?',
      'choices': {'A': 'President', 'B': 'People', 'C': 'Senate', 'D': 'Court'},
      'correctAnswer': 'B',
      'explanation': 'Article II, Section 1.',
    }),
  ];

  @override
  Future<Map<String, List<QuestionModel>>> fetchAllQuestions({
    bool activeOnly = true,
  }) async =>
      {'General Information': items};

  @override
  Future<List<QuestionModel>> fetchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) async =>
      items;

  @override
  Future<QuestionModel?> fetchQuestion(String category, String questionId) async =>
      items.first;

  @override
  Stream<List<QuestionModel>> watchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) =>
      const Stream.empty();

  @override
  Future<void> saveQuestion(QuestionModel question, {String? previousCategory}) async {}

  @override
  Future<void> deleteQuestion(String category, String questionId) async {}

  @override
  Future<void> importQuestions(List<QuestionModel> questions) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
  });

  testWidgets('BookmarkedQuestionsScreen shows saved bookmarks and removes them',
      (tester) async {
    await LocalStorageService.instance.toggleBookmarkedQuestion('GI000001');

    final qProvider = QuestionProvider(questionRepository: _FakeQuestionRepo());

    await tester.pumpWidget(
      ChangeNotifierProvider<QuestionProvider>.value(
        value: qProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BookmarkedQuestionsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Bookmarked Questions'), findsOneWidget);
    expect(find.text('1 saved question ready to review'.replaceAll(' ready to review', '')),
        findsOneWidget);
    expect(find.text('Where does sovereignty reside?'), findsOneWidget);
    expect(find.text('Practice All'), findsOneWidget);

    // Remove bookmark
    await tester.tap(find.byIcon(Icons.bookmark_remove_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Where does sovereignty reside?'), findsNothing);
    expect(LocalStorageService.instance.getBookmarkedQuestionIds(), isEmpty);
  });
}
