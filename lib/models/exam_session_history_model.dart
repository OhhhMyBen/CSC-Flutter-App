import 'dart:convert';

import '../core/helpers/map_parsing.dart';
import 'tracked_question_model.dart';

/// Exam attempt record stored at `/history/{parentKey}/{sessionId}`.
class ExamSessionHistoryModel {
  const ExamSessionHistoryModel({
    required this.sessionId,
    required this.userIdentifier,
    required this.category,
    required this.correctCount,
    required this.wrongCount,
    required this.finalScore,
    required this.totalQuestionsCount,
    required this.timestamp,
    required this.questionsTracked,
  });

  final String sessionId;
  final String userIdentifier;
  final String category;
  final int correctCount;
  final int wrongCount;
  final int finalScore;
  final int totalQuestionsCount;
  final String timestamp;
  final Map<String, TrackedQuestionModel> questionsTracked;

  factory ExamSessionHistoryModel.fromMap(
    Map<String, dynamic> map, {
    String? sessionId,
  }) {
    final rawTracked = toStringMap(map['questionsTracked']);
    final parsedTracked = <String, TrackedQuestionModel>{};
    rawTracked.forEach((qId, val) {
      if (val is Map) {
        parsedTracked[qId] = TrackedQuestionModel.fromMap(
          toStringMap(val),
          id: qId,
        );
      }
    });

    return ExamSessionHistoryModel(
      sessionId: asString(map['sessionId'], sessionId ?? ''),
      userIdentifier: asString(map['userIdentifier']),
      category: asString(map['category']),
      correctCount: asInt(map['correctCount']),
      wrongCount: asInt(map['wrongCount']),
      finalScore: asInt(map['finalScore']),
      totalQuestionsCount: asInt(map['totalQuestionsCount']),
      timestamp: asString(map['timestamp']),
      questionsTracked: parsedTracked,
    );
  }

  factory ExamSessionHistoryModel.fromJson(String source) =>
      ExamSessionHistoryModel.fromMap(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toMap() => {
        'sessionId': sessionId,
        'userIdentifier': userIdentifier,
        'category': category,
        'correctCount': correctCount,
        'wrongCount': wrongCount,
        'finalScore': finalScore,
        'totalQuestionsCount': totalQuestionsCount,
        'timestamp': timestamp,
        'questionsTracked': questionsTracked.map((k, v) => MapEntry(k, v.toMap())),
      };

  String toJson() => jsonEncode(toMap());
}
