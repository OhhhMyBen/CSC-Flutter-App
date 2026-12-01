import '../app/constants/app_constants.dart';
import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import 'content_status.dart';

/// A quiz question stored at `/questions/{category}/{id}`.
///
/// Parsing is tolerant: optional fields may be absent in legacy data.
class QuestionModel {
  const QuestionModel({
    required this.id,
    required this.category,
    required this.subcategory,
    required this.difficulty,
    required this.question,
    required this.choices,
    required this.correctAnswer,
    required this.explanation,
    required this.keywords,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.updatedBy,
    this.rawKeywords,
  });

  final String id;
  final String category;
  final String subcategory;
  final String difficulty;
  final String question;

  /// Keys are answer letters (`A`..`D`).
  final Map<String, String> choices;
  final String correctAnswer;
  final String explanation;
  final List<String> keywords;
  final Object? rawKeywords;
  final ContentStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? updatedBy;

  bool get isActive => status == ContentStatus.active;

  /// Whether [answer] is the correct answer key.
  bool isCorrect(String? answer) =>
      answer != null && answer.toUpperCase() == correctAnswer.toUpperCase();

  /// Choice keys in display order that actually have text.
  List<String> get orderedChoiceKeys => AppConstants.choiceKeys
      .where((k) => (choices[k] ?? '').trim().isNotEmpty)
      .toList(growable: false);

  factory QuestionModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
    String? category,
  }) {
    final now = nowUtc();
    final rawChoices = toStringMap(map['choices']);
    return QuestionModel(
      id: asString(map['id'], id ?? ''),
      category: category ?? asString(map['category']),
      subcategory: asString(map['subcategory']),
      difficulty: asString(map['difficulty'], 'medium').toLowerCase(),
      question: asString(map['question']),
      choices: rawChoices.map((k, v) => MapEntry(k.toUpperCase(), asString(v))),
      correctAnswer: asString(map['correctAnswer']).toUpperCase(),
      explanation: asString(map['explanation']),
      keywords: toStringList(map['keywords']),
      rawKeywords: map['keywords'],
      status: ContentStatus.fromValue(map['status']),
      createdAt: parseIso(map['createdAt']) ?? now,
      updatedAt: parseIso(map['updatedAt']) ?? now,
      updatedBy: asNullableString(map['updatedBy']),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'category': category,
        'subcategory': subcategory,
        'difficulty': difficulty,
        'question': question,
        'choices': choices,
        'correctAnswer': correctAnswer,
        'explanation': explanation,
        'keywords': rawKeywords ?? keywords,
        'status': status.value,
        'createdAt': createdAt.toIsoUtc(),
        'updatedAt': updatedAt.toIsoUtc(),
        if (updatedBy != null) 'updatedBy': updatedBy,
      };
}
