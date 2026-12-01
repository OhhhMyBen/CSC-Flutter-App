import 'dart:async';

import 'package:csc_app/models/content_status.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/providers/question_provider.dart';
import 'package:csc_app/repositories/question_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeQuestionRepository implements QuestionRepository {
  List<QuestionModel> questions = [
    QuestionModel.fromMap({
      'id': 'GI001',
      'category': 'General Information',
      'difficulty': 'easy',
      'question': 'What is the supreme law of the land?',
      'choices': {'A': 'Civil Code', 'B': 'Constitution', 'C': 'Labor Code', 'D': 'Penal Code'},
      'correctAnswer': 'B',
      'status': ContentStatus.active.value,
    }),
    QuestionModel.fromMap({
      'id': 'NUM001',
      'category': 'Numerical Ability',
      'difficulty': 'hard',
      'question': 'If 3x + 5 = 20, what is x?',
      'choices': {'A': '3', 'B': '4', 'C': '5', 'D': '6'},
      'correctAnswer': 'C',
      'status': ContentStatus.active.value,
    }),
  ];

  final controller = StreamController<List<QuestionModel>>.broadcast();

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
  Stream<List<QuestionModel>> watchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) {
    return controller.stream;
  }

  @override
  Future<QuestionModel?> fetchQuestion(String category, String questionId) async {
    final idx = questions.indexWhere((q) => q.category == category && q.id == questionId);
    return idx >= 0 ? questions[idx] : null;
  }

  @override
  Future<void> saveQuestion(QuestionModel question, {String? previousCategory}) async {
    final idx = questions.indexWhere((q) => q.id == question.id);
    if (idx >= 0) {
      questions[idx] = question;
    } else {
      questions.add(question);
    }
  }

  @override
  Future<void> deleteQuestion(String category, String questionId) async {
    questions.removeWhere((q) => q.category == category && q.id == questionId);
  }

  @override
  Future<void> importQuestions(List<QuestionModel> newQuestions) async {
    for (final q in newQuestions) {
      await saveQuestion(q);
    }
  }
}

void main() {
  late FakeQuestionRepository repo;
  late QuestionProvider provider;

  setUp(() {
    repo = FakeQuestionRepository();
    provider = QuestionProvider(questionRepository: repo);
  });

  test('loads all questions', () async {
    expect(provider.questions, isEmpty);
    await provider.loadAllQuestions();
    expect(provider.questions.length, 2);
  });

  test('filters questions by difficulty and search query', () async {
    await provider.loadAllQuestions();

    provider.setSelectedDifficulty('easy');
    expect(provider.questions.length, 1);
    expect(provider.questions.first.id, 'GI001');

    provider.setSelectedDifficulty('all');
    provider.setSearchQuery('3x');
    expect(provider.questions.length, 1);
    expect(provider.questions.first.id, 'NUM001');
  });

  test('saves and imports questions', () async {
    await provider.loadAllQuestions();
    expect(provider.questions.length, 2);

    final newQuestion = QuestionModel.fromMap({
      'id': 'GI002',
      'category': 'General Information',
      'difficulty': 'medium',
      'question': 'Who is the Head of State in the Philippines?',
      'choices': {'A': 'President', 'B': 'Prime Minister', 'C': 'Chief Justice', 'D': 'Senate President'},
      'correctAnswer': 'A',
    });

    final ok = await provider.saveQuestion(newQuestion);
    expect(ok, isTrue);
    expect(provider.questions.length, 3);
  });
}
