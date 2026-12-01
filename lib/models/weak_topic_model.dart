import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

/// A question the student answered wrong, stored at
/// `/weakTopics/{uid}/{questionId}`.
class WeakTopicModel {
  const WeakTopicModel({
    required this.questionId,
    required this.category,
    required this.subcategory,
    required this.wrongCount,
    required this.correctCount,
    required this.consecutiveCorrect,
    required this.mastered,
    this.lastWrongAt,
    this.lastCorrectAt,
  });

  final String questionId;
  final String category;
  final String subcategory;
  final int wrongCount;
  final int correctCount;

  /// Consecutive correct review answers since the last wrong answer.
  final int consecutiveCorrect;
  final bool mastered;
  final DateTime? lastWrongAt;
  final DateTime? lastCorrectAt;

  /// Applies a wrong answer: wrongCount++ and mastery is reset.
  WeakTopicModel recordWrong() => WeakTopicModel(
        questionId: questionId,
        category: category,
        subcategory: subcategory,
        wrongCount: wrongCount + 1,
        correctCount: correctCount,
        consecutiveCorrect: 0,
        mastered: false,
        lastWrongAt: nowUtc(),
        lastCorrectAt: lastCorrectAt,
      );

  /// Applies a correct answer: correctCount++ and marks mastered once
  /// [threshold] consecutive correct answers are reached.
  WeakTopicModel recordCorrect({required int threshold}) {
    final streak = consecutiveCorrect + 1;
    return WeakTopicModel(
      questionId: questionId,
      category: category,
      subcategory: subcategory,
      wrongCount: wrongCount,
      correctCount: correctCount + 1,
      consecutiveCorrect: streak,
      mastered: streak >= threshold,
      lastWrongAt: lastWrongAt,
      lastCorrectAt: nowUtc(),
    );
  }

  factory WeakTopicModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return WeakTopicModel(
      questionId: asString(map['questionId'], id ?? ''),
      category: asString(map['category']),
      subcategory: asString(map['subcategory']),
      wrongCount: asInt(map['wrongCount']),
      correctCount: asInt(map['correctCount']),
      consecutiveCorrect: asInt(map['consecutiveCorrect']),
      mastered: asBool(map['mastered']),
      lastWrongAt: parseIso(map['lastWrongAt']),
      lastCorrectAt: parseIso(map['lastCorrectAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'questionId': questionId,
        'category': category,
        'subcategory': subcategory,
        'wrongCount': wrongCount,
        'correctCount': correctCount,
        'consecutiveCorrect': consecutiveCorrect,
        'mastered': mastered,
        'lastWrongAt': lastWrongAt?.toIsoUtc(),
        'lastCorrectAt': lastCorrectAt?.toIsoUtc(),
      };
}
