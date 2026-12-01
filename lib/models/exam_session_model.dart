import 'dart:convert';

import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

enum ExamMode {
  practice,
  mock;

  String get value => name;

  String get label => this == practice ? 'Practice' : 'Mock Exam';

  static ExamMode fromValue(Object? value) =>
      value?.toString().toLowerCase() == 'mock' ? mock : practice;
}

/// An in-progress exam. Persisted locally (SharedPreferences) after every
/// answer so the student can resume.
class ExamSessionModel {
  const ExamSessionModel({
    required this.sessionId,
    required this.userId,
    required this.mode,
    required this.category,
    required this.questionIds,
    required this.currentIndex,
    required this.answers,
    required this.startedAt,
    required this.updatedAt,
    required this.completed,
  });

  final String sessionId;
  final String userId;
  final ExamMode mode;
  final String category;
  final List<String> questionIds;
  final int currentIndex;

  /// questionId -> selected choice key. A timed-out question is stored as `''`.
  final Map<String, String> answers;
  final DateTime startedAt;
  final DateTime updatedAt;
  final bool completed;

  int get total => questionIds.length;

  factory ExamSessionModel.fromMap(Map<String, dynamic> map) {
    final now = nowUtc();
    return ExamSessionModel(
      sessionId: asString(map['sessionId']),
      userId: asString(map['userId']),
      mode: ExamMode.fromValue(map['mode']),
      category: asString(map['category']),
      questionIds: toStringList(map['questionIds']),
      currentIndex: asInt(map['currentIndex']),
      answers: toStringMap(map['answers']).map((k, v) => MapEntry(k, asString(v))),
      startedAt: parseIso(map['startedAt']) ?? now,
      updatedAt: parseIso(map['updatedAt']) ?? now,
      completed: asBool(map['completed']),
    );
  }

  factory ExamSessionModel.fromJson(String source) =>
      ExamSessionModel.fromMap(toStringMap(jsonDecode(source)));

  Map<String, dynamic> toMap() => {
        'sessionId': sessionId,
        'userId': userId,
        'mode': mode.value,
        'category': category,
        'questionIds': questionIds,
        'currentIndex': currentIndex,
        'answers': answers,
        'startedAt': startedAt.toIsoUtc(),
        'updatedAt': updatedAt.toIsoUtc(),
        'completed': completed,
      };

  String toJson() => jsonEncode(toMap());

  ExamSessionModel copyWith({
    int? currentIndex,
    Map<String, String>? answers,
    bool? completed,
  }) {
    return ExamSessionModel(
      sessionId: sessionId,
      userId: userId,
      mode: mode,
      category: category,
      questionIds: questionIds,
      currentIndex: currentIndex ?? this.currentIndex,
      answers: answers ?? this.answers,
      startedAt: startedAt,
      updatedAt: nowUtc(),
      completed: completed ?? this.completed,
    );
  }
}
