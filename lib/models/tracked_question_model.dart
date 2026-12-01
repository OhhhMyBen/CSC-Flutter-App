import 'dart:convert';

import '../core/helpers/map_parsing.dart';

/// Question outcome record inside `/history/{parentKey}/{sessionId}/questionsTracked/{questionId}`.
class TrackedQuestionModel {
  const TrackedQuestionModel({
    required this.id,
    required this.question,
    required this.userSelection,
    required this.correctAnswer,
    required this.isCorrect,
    this.explanation = '',
    this.keywords,
  });

  final String id;
  final String question;
  final String userSelection;
  final String correctAnswer;
  final bool isCorrect;
  final String explanation;
  final Object? keywords;

  factory TrackedQuestionModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return TrackedQuestionModel(
      id: asString(map['id'], id ?? ''),
      question: asString(map['question']),
      userSelection: asString(map['userSelection']),
      correctAnswer: asString(map['correctAnswer']),
      isCorrect: asBool(map['isCorrect']),
      explanation: asString(map['explanation']),
      keywords: map['keywords'],
    );
  }

  factory TrackedQuestionModel.fromJson(String source) =>
      TrackedQuestionModel.fromMap(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toMap() => {
        'id': id,
        'question': question,
        'userSelection': userSelection,
        'correctAnswer': correctAnswer,
        'isCorrect': isCorrect,
        'explanation': explanation,
        if (keywords != null) 'keywords': keywords,
      };

  String toJson() => jsonEncode(toMap());
}
