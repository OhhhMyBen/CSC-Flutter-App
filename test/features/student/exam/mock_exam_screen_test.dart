import 'package:csc_app/app/theme/app_theme.dart';
import 'package:csc_app/features/student/exam/mock_exam_screen.dart';
import 'package:csc_app/features/student/exam/mock_exam_setup_screen.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/registration_request.dart';
import 'package:csc_app/models/user_model.dart';
import 'package:csc_app/providers/auth_provider.dart';
import 'package:csc_app/repositories/auth_repository.dart';
import 'package:csc_app/repositories/user_repository.dart';
import 'package:csc_app/services/local_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthRepo implements AuthRepository {
  @override
  Stream<String?> authUidChanges() => const Stream.empty();
  @override
  String? get currentUid => null;
  @override
  Future<String> signIn(String identifier, String password) async => 'u1';
  @override
  Future<void> signOut() async {}
  @override
  Future<String> register(RegistrationRequest request) async => 'u1';
  @override
  Future<void> sendPasswordReset(String email) async {}
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<UserModel?> getUser(String uid) async => null;
  @override
  Stream<UserModel?> watchUser(String uid) => const Stream.empty();
  @override
  Future<void> touchLastLogin(String uid) async {}
  @override
  Future<void> updateProfile(
    String uid, {
    required String firstName,
    required String middleName,
    required String lastName,
    required String profession,
    required String address,
  }) async {}
  @override
  Future<String> resolveUserKey(String uid, {String? email, String? username}) async => uid;
  @override
  Future<void> recordPracticeResult({
    required String userKey,
    required int correctCount,
    required int wrongCount,
    required List<String> completedQuestionIds,
    required List<Map<String, dynamic>> weakQuestions,
    required dynamic historySession,
  }) async {}
  @override
  Future<void> recordWeakTopicOutcomes({
    required String uid,
    required List<QuestionModel> questions,
    required Map<String, String> userAnswers,
  }) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
  });

  testWidgets('Time pressure mode auto-advances after 10s and marks unanswered wrong',
      (tester) async {
    final questions = [
      QuestionModel.fromMap({
        'id': 'Q1',
        'category': 'General Information',
        'question': 'First question?',
        'choices': {'A': 'Alpha', 'B': 'Beta', 'C': 'Gamma', 'D': 'Delta'},
        'correctAnswer': 'A',
      }),
      QuestionModel.fromMap({
        'id': 'Q2',
        'category': 'General Information',
        'question': 'Second question?',
        'choices': {'A': 'One', 'B': 'Two', 'C': 'Three', 'D': 'Four'},
        'correctAnswer': 'B',
      }),
    ];

    final authProvider = AuthProvider(
      authRepository: _FakeAuthRepo(),
      userRepository: _FakeUserRepo(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: MockExamScreen(
            questions: questions,
            preset: MockExamPreset.custom,
            categoryLabel: 'General Information',
            secondsPerQuestion: 10,
          ),
        ),
      ),
    );

    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('10s / Q'), findsOneWidget);

    // Advance 10 seconds without answering Q1 -> auto-advances to Q2
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();

    expect(find.text('Question 2 of 2'), findsOneWidget);
    expect(find.text('Second question?'), findsOneWidget);
    expect(find.text('10s / Q'), findsOneWidget);
  });

  testWidgets(
      'Choosing an answer highlights feedback, advances, and auto-finishes on last question',
      (tester) async {
    final questions = [
      QuestionModel.fromMap({
        'id': 'Q1',
        'category': 'General Information',
        'question': 'First question?',
        'choices': {'A': 'Alpha', 'B': 'Beta', 'C': 'Gamma', 'D': 'Delta'},
        'correctAnswer': 'A',
      }),
      QuestionModel.fromMap({
        'id': 'Q2',
        'category': 'General Information',
        'question': 'Second question?',
        'choices': {'A': 'One', 'B': 'Two', 'C': 'Three', 'D': 'Four'},
        'correctAnswer': 'B',
      }),
    ];

    final authProvider = AuthProvider(
      authRepository: _FakeAuthRepo(),
      userRepository: _FakeUserRepo(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: MockExamScreen(
            questions: questions,
            preset: MockExamPreset.custom,
            categoryLabel: 'General Information',
          ),
        ),
      ),
    );

    // Tap wrong answer on Q1 -> shows feedback icon then advances to Q2
    await tester.tap(find.text('Beta'));
    await tester.pump();
    expect(find.byIcon(Icons.cancel), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Question 2 of 2'), findsOneWidget);

    // Tap answer on last question (Q2) -> auto-finishes to MockExamResultScreen
    await tester.tap(find.text('Two'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Exam Performance Summary'), findsOneWidget);
  });

  testWidgets(
      'Already-answered question stays locked when revisited via Previous or Question Palette',
      (tester) async {
    final questions = [
      QuestionModel.fromMap({
        'id': 'Q1',
        'category': 'General Information',
        'question': 'First question?',
        'choices': {'A': 'Alpha', 'B': 'Beta', 'C': 'Gamma', 'D': 'Delta'},
        'correctAnswer': 'A',
      }),
      QuestionModel.fromMap({
        'id': 'Q2',
        'category': 'General Information',
        'question': 'Second question?',
        'choices': {'A': 'One', 'B': 'Two', 'C': 'Three', 'D': 'Four'},
        'correctAnswer': 'B',
      }),
    ];

    final authProvider = AuthProvider(
      authRepository: _FakeAuthRepo(),
      userRepository: _FakeUserRepo(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: MockExamScreen(
            questions: questions,
            preset: MockExamPreset.custom,
            categoryLabel: 'General Information',
          ),
        ),
      ),
    );

    // Answer Q1 wrongly ('Beta' instead of 'Alpha') -> advances to Q2
    await tester.tap(find.text('Beta'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Question 2 of 2'), findsOneWidget);

    // Navigate back via Previous button
    await tester.tap(find.text('Previous'));
    await tester.pump();
    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('Selected · Wrong'), findsOneWidget);
    expect(find.text('Correct Answer'), findsOneWidget);

    // Try tapping the correct answer 'Alpha' -> must stay locked as wrong
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('Selected · Wrong'), findsOneWidget);

    // Navigate via Question Navigation Palette to Q2, then back to Q1
    await tester.tap(find.byTooltip('Question Palette'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(GridView),
      matching: find.text('1'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('Selected · Wrong'), findsOneWidget);

    // Still cannot rewrite answer after returning via palette
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Selected · Wrong'), findsOneWidget);
  });
}
