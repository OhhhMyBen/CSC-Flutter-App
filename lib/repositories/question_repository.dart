import '../app/constants/firebase_paths.dart';
import '../core/helpers/app_logger.dart';
import '../core/helpers/map_parsing.dart';
import '../models/question_model.dart';
import '../services/firebase_database_service.dart';

/// Question access. Only the requested category is downloaded.
abstract class QuestionRepository {
  Future<List<QuestionModel>> fetchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  });

  Future<Map<String, List<QuestionModel>>> fetchAllQuestions({
    bool activeOnly = true,
  });

  Stream<List<QuestionModel>> watchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  });

  Future<QuestionModel?> fetchQuestion(String category, String questionId);

  Future<void> saveQuestion(QuestionModel question, {String? previousCategory});

  Future<void> deleteQuestion(String category, String questionId);

  Future<void> importQuestions(List<QuestionModel> questions);
}

class FirebaseQuestionRepository implements QuestionRepository {
  FirebaseQuestionRepository(this._db);

  final FirebaseDatabaseService _db;

  @override
  Future<List<QuestionModel>> fetchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) async {
    final map = await _db.getMap(FirebasePaths.questionsOf(category));
    return _parseQuestionMap(map, category: category, activeOnly: activeOnly);
  }

  @override
  Future<Map<String, List<QuestionModel>>> fetchAllQuestions({
    bool activeOnly = true,
  }) async {
    final rootMap = await _db.getMap(FirebasePaths.questions);
    if (rootMap == null) return {};

    final result = <String, List<QuestionModel>>{};
    for (final entry in rootMap.entries) {
      final categoryName = entry.key;
      final categoryMap = toStringMap(entry.value);
      final questions = _parseQuestionMap(
        categoryMap,
        category: categoryName,
        activeOnly: activeOnly,
      );
      if (questions.isNotEmpty) {
        result[categoryName] = questions;
      }
    }
    return result;
  }

  @override
  Stream<List<QuestionModel>> watchQuestionsByCategory(
    String category, {
    bool activeOnly = true,
  }) {
    return _db.watchMap(FirebasePaths.questionsOf(category)).map(
          (map) => _parseQuestionMap(
            map,
            category: category,
            activeOnly: activeOnly,
          ),
        );
  }

  @override
  Future<QuestionModel?> fetchQuestion(String category, String questionId) async {
    final map = await _db.getMap(FirebasePaths.question(category, questionId));
    return map == null
        ? null
        : QuestionModel.fromMap(map, id: questionId, category: category);
  }

  @override
  Future<void> saveQuestion(
    QuestionModel question, {
    String? previousCategory,
  }) async {
    final updates = <String, dynamic>{
      FirebasePaths.question(question.category, question.id): question.toMap(),
    };
    if (previousCategory != null &&
        previousCategory.isNotEmpty &&
        previousCategory != question.category) {
      // Remove old location if category changed
      await _db.remove(FirebasePaths.question(previousCategory, question.id));
    }
    await _db.update(updates);
  }

  @override
  Future<void> deleteQuestion(String category, String questionId) async {
    await _db.remove(FirebasePaths.question(category, questionId));
  }

  @override
  Future<void> importQuestions(List<QuestionModel> questions) async {
    final updates = <String, dynamic>{};
    for (final q in questions) {
      updates[FirebasePaths.question(q.category, q.id)] = q.toMap();
    }
    if (updates.isNotEmpty) {
      await _db.update(updates);
    }
  }

  List<QuestionModel> _parseQuestionMap(
    Map<String, dynamic>? map, {
    required String category,
    required bool activeOnly,
  }) {
    if (map == null) return const [];

    final questions = <QuestionModel>[];
    for (final entry in map.entries) {
      final data = toStringMap(entry.value);
      if (data.isEmpty) continue;
      final question =
          QuestionModel.fromMap(data, id: entry.key, category: category);
      if (question.question.isEmpty || question.orderedChoiceKeys.length < 2) {
        AppLogger.warn(
            'QuestionRepository', 'Skipping malformed question ${entry.key}');
        continue;
      }
      if (activeOnly && !question.isActive) continue;
      questions.add(question);
    }
    return questions;
  }
}
