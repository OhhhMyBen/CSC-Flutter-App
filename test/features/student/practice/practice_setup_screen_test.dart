import 'dart:async';

import 'package:csc_app/app/theme/app_theme.dart';
import 'package:csc_app/features/student/practice/practice_setup_screen.dart';
import 'package:csc_app/models/content_status.dart';
import 'package:csc_app/models/exam_session_model.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/registration_request.dart';
import 'package:csc_app/models/user_model.dart';
import 'package:csc_app/providers/auth_provider.dart';
import 'package:csc_app/providers/question_provider.dart';
import 'package:csc_app/repositories/auth_repository.dart';
import 'package:csc_app/repositories/question_repository.dart';
import 'package:csc_app/repositories/user_repository.dart';
import 'package:csc_app/services/local_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeQuestionRepository implements QuestionRepository {
  List<QuestionModel> questions = [
    QuestionModel.fromMap({
      'id': 'GI001',
      'category': 'General Information',
      'subcategory': 'Philippine Constitution',
      'difficulty': 'easy',
      'question': 'What is the supreme law of the land?',
      'choices': {'A': 'Civil Code', 'B': 'Constitution', 'C': 'Labor Code', 'D': 'Penal Code'},
      'correctAnswer': 'B',
      'status': ContentStatus.active.value,
    }),
    QuestionModel.fromMap({
      'id': 'NUM001',
      'category': 'Numerical Ability',
      'subcategory': 'Algebra',
      'difficulty': 'hard',
      'question': 'If 3x + 5 = 20, what is x?',
      'choices': {'A': '3', 'B': '4', 'C': '5', 'D': '6'},
      'correctAnswer': 'C',
      'status': ContentStatus.active.value,
    }),
  ];

  @override
  Future<List<QuestionModel>> fetchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) async {
    return questions.where((q) => q.category == category).toList();
  }

  @override
  Future<Map<String, List<QuestionModel>>> fetchAllQuestions({
    bool activeOnly = true,
  }) async {
    final result = <String, List<QuestionModel>>{};
    for (final q in questions) {
      result.putIfAbsent(q.category, () => []).add(q);
    }
    return result;
  }

  @override
  Future<QuestionModel?> fetchQuestion(String category, String questionId) async {
    try {
      return questions.firstWhere((q) => q.category == category && q.id == questionId);
    } catch (_) {
      return null;
    }
  }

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
  Future<void> importQuestions(List<QuestionModel> newQuestions) async {}
}

class _FakeAuthRepository implements AuthRepository {
  final StreamController<String?> controller = StreamController<String?>.broadcast();

  @override
  Stream<String?> authUidChanges() => controller.stream;

  @override
  String? get currentUid => 'uid1';

  @override
  Future<String> signIn(String identifier, String password) async => 'uid1';

  @override
  Future<void> signOut() async {}

  @override
  Future<String> register(RegistrationRequest request) async => 'uid1';

  @override
  Future<void> sendPasswordReset(String email) async {}
}

class _FakeUserRepository implements UserRepository {
  @override
  Future<UserModel?> getUser(String uid) async => UserModel.fromMap(
        {
          'username': 'student1',
          'email': 'student1@example.com',
          'role': 'student',
          'status': 'active',
        },
        id: uid,
      );
  @override
  Stream<UserModel?> watchUser(String uid) => Stream.value(
        UserModel.fromMap(
          {
            'username': 'student1',
            'email': 'student1@example.com',
            'role': 'student',
            'status': 'active',
          },
          id: uid,
        ),
      );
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

  testWidgets('PracticeSetupScreen renders categories and controls correctly',
      (tester) async {
    final qRepo = _FakeQuestionRepository();
    final qProvider = QuestionProvider(questionRepository: qRepo);
    final aProvider = AuthProvider(
      authRepository: _FakeAuthRepository(),
      userRepository: _FakeUserRepository(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<QuestionProvider>.value(value: qProvider),
          ChangeNotifierProvider<AuthProvider>.value(value: aProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const PracticeSetupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Practice Mode Setup'), findsOneWidget);
    expect(find.text('Customize Your Practice'), findsOneWidget);
    expect(find.text('Select Category'), findsOneWidget);
    expect(find.text('Randomize Question Order'), findsOneWidget);
    expect(find.text('Start Practice Session'), findsOneWidget);
  });

  testWidgets('PracticeSetupScreen renders with AppTheme and a saved session',
      (tester) async {
    final qRepo = _FakeQuestionRepository();
    qRepo.questions = [
      QuestionModel.fromMap({
        'id': 'GI000001',
        'category': 'General Information',
        'subcategory': 'Constitution',
        'question': 'According to the 1987 Constitution, where does sovereignty reside?',
        'choices': {'A': 'The President', 'B': 'The people', 'C': 'Congress', 'D': 'Supreme Court'},
        'correctAnswer': 'B',
        'keywords': {
          'concepts': ['Sovereignty'],
          'search': ['sovereignty'],
        },
      }),
    ];
    final qProvider = QuestionProvider(questionRepository: qRepo);
    final fakeAuthRepo = _FakeAuthRepository();
    final fakeUserRepo = _FakeUserRepository();
    final aProvider = AuthProvider(
      authRepository: fakeAuthRepo,
      userRepository: fakeUserRepo,
    );
    aProvider.init();
    fakeAuthRepo.controller.add('uid1');
    await tester.pump();

    await LocalStorageService.instance.saveExamSession(
      ExamSessionModel(
        sessionId: 'sess1',
        userId: 'uid1',
        mode: ExamMode.practice,
        category: 'General Information',
        questionIds: const ['GI000001'],
        currentIndex: 0,
        answers: const {},
        startedAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
        completed: false,
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<QuestionProvider>.value(value: qProvider),
          ChangeNotifierProvider<AuthProvider>.value(value: aProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const PracticeSetupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Resumable Practice Session'), findsOneWidget);
    expect(find.text('Resume Session'), findsOneWidget);
    expect(find.text('Start Practice Session'), findsOneWidget);
  });

  testWidgets(
      'Question count dropdown offers 10, 20, 30, Custom and enforces database limit',
      (tester) async {
    final qRepo = _FakeQuestionRepository();
    qRepo.questions = List.generate(
      35,
      (i) => QuestionModel.fromMap({
        'id': 'GI${i + 1}',
        'category': 'General Information',
        'subcategory': 'Constitution',
        'question': 'Question ${i + 1}?',
        'choices': {'A': 'Opt A', 'B': 'Opt B', 'C': 'Opt C', 'D': 'Opt D'},
        'correctAnswer': 'A',
      }),
    );
    final qProvider = QuestionProvider(questionRepository: qRepo);
    final aProvider = AuthProvider(
      authRepository: _FakeAuthRepository(),
      userRepository: _FakeUserRepository(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<QuestionProvider>.value(value: qProvider),
          ChangeNotifierProvider<AuthProvider>.value(value: aProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const PracticeSetupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Number of Questions'), findsOneWidget);
    expect(find.text('10 Questions'), findsOneWidget);

    // Open the Number of Questions dropdown
    await tester.tap(find.text('10 Questions'));
    await tester.pumpAndSettle();

    expect(find.text('20 Questions'), findsOneWidget);
    expect(find.text('30 Questions'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    // Select Custom
    await tester.tap(find.text('Custom').last);
    await tester.pumpAndSettle();

    final customField = find.widgetWithText(TextFormField, 'Custom Number of Questions');
    expect(customField, findsOneWidget);

    // Non-digits and numbers > 35 are rejected by the input formatter
    await tester.enterText(customField, 'abc');
    await tester.pump();
    expect(tester.widget<TextFormField>(customField).controller?.text, isEmpty);

    await tester.enterText(customField, '36');
    await tester.pump();
    expect(tester.widget<TextFormField>(customField).controller?.text, isEmpty);

    await tester.enterText(customField, '25');
    await tester.pump();
    expect(tester.widget<TextFormField>(customField).controller?.text, '25');
  });
}
