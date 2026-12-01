import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import 'exam_session_model.dart';

/// Per-question outcome stored inside an exam result.
class AnswerDetail {
  const AnswerDetail({required this.selected, required this.correct});

  /// Null/empty when unanswered or timed out.
  final String? selected;
  final bool correct;

  factory AnswerDetail.fromMap(Map<String, dynamic> map) => AnswerDetail(
        selected: asNullableString(map['selected']),
        correct: asBool(map['correct']),
      );

  Map<String, dynamic> toMap() => {'selected': selected ?? '', 'correct': correct};
}

/// A completed exam stored at `/examResults/{id}`.
class ExamResultModel {
  const ExamResultModel({
    required this.id,
    required this.userId,
    required this.mode,
    required this.category,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.unanswered,
    required this.accuracy,
    required this.startedAt,
    required this.completedAt,
    required this.timeUsedSeconds,
    required this.answers,
  });

  final String id;
  final String userId;
  final ExamMode mode;
  final String category;
  final int totalQuestions;
  final int correctAnswers;
  final int wrongAnswers;
  final int unanswered;

  /// Percentage 0-100.
  final double accuracy;
  final DateTime startedAt;
  final DateTime completedAt;
  final int timeUsedSeconds;

  /// questionId -> outcome.
  final Map<String, AnswerDetail> answers;

  factory ExamResultModel.fromMap(Map<String, dynamic> map, {String? id}) {
    final now = nowUtc();
    return ExamResultModel(
      id: asString(map['id'], id ?? ''),
      userId: asString(map['userId']),
      mode: ExamMode.fromValue(map['mode']),
      category: asString(map['category']),
      totalQuestions: asInt(map['totalQuestions']),
      correctAnswers: asInt(map['correctAnswers']),
      wrongAnswers: asInt(map['wrongAnswers']),
      unanswered: asInt(map['unanswered']),
      accuracy: asDouble(map['accuracy']),
      startedAt: parseIso(map['startedAt']) ?? now,
      completedAt: parseIso(map['completedAt']) ?? now,
      timeUsedSeconds: asInt(map['timeUsedSeconds']),
      answers: toStringMap(map['answers']).map(
        (k, v) => MapEntry(k, AnswerDetail.fromMap(toStringMap(v))),
      ),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'mode': mode.value,
        'category': category,
        'totalQuestions': totalQuestions,
        'correctAnswers': correctAnswers,
        'wrongAnswers': wrongAnswers,
        'unanswered': unanswered,
        'accuracy': accuracy,
        'startedAt': startedAt.toIsoUtc(),
        'completedAt': completedAt.toIsoUtc(),
        'timeUsedSeconds': timeUsedSeconds,
        'answers': answers.map((k, v) => MapEntry(k, v.toMap())),
      };
}
