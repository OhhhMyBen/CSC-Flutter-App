import 'dart:convert';

import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import '../core/utils/id_generator.dart';
import '../core/validators/validators.dart';
import '../models/content_status.dart';
import '../models/question_model.dart';

class ImportItemError {
  const ImportItemError({
    required this.index,
    required this.questionId,
    required this.message,
  });

  final int index;
  final String questionId;
  final String message;
}

class QuestionImportResult {
  const QuestionImportResult({
    required this.validQuestions,
    required this.errors,
    required this.totalProcessed,
  });

  final List<QuestionModel> validQuestions;
  final List<ImportItemError> errors;
  final int totalProcessed;

  bool get hasErrors => errors.isNotEmpty;
  bool get isSuccess => errors.isEmpty && validQuestions.isNotEmpty;
}

/// Utility service to parse, validate, and export quiz questions from JSON.
class QuestionImportExportService {
  const QuestionImportExportService._();

  /// Parses a raw JSON string into [QuestionImportResult].
  ///
  /// Supports:
  /// - JSON array of question objects: `[ { ... }, { ... } ]`
  /// - Category-keyed JSON object: `{ "General Information": [ ... ], "Numerical": [ ... ] }`
  /// - Nested objects with `questionsTracked` or `questions` keys.
  static QuestionImportResult parseJson(
    String jsonContent, {
    String? defaultCategory,
  }) {
    final errors = <ImportItemError>[];
    final validQuestions = <QuestionModel>[];
    int processedCount = 0;

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } catch (e) {
      return QuestionImportResult(
        validQuestions: const [],
        errors: [
          ImportItemError(
            index: 0,
            questionId: 'N/A',
            message: 'Invalid JSON format: ${e.toString()}',
          ),
        ],
        totalProcessed: 0,
      );
    }

    final rawItems = <Map<String, dynamic>>[];

    if (decoded is List) {
      for (final item in decoded) {
        if (item is Map) {
          rawItems.add(toStringMap(item));
        }
      }
    } else if (decoded is Map) {
      final map = toStringMap(decoded);

      // Check if it's a wrapper object like { "questions": [...] } or { "questionsTracked": {...} }
      if (map.containsKey('questions') && map['questions'] is List) {
        for (final item in (map['questions'] as List)) {
          if (item is Map) rawItems.add(toStringMap(item));
        }
      } else if (map.containsKey('questionsTracked') && map['questionsTracked'] is Map) {
        for (final entry in (map['questionsTracked'] as Map).entries) {
          if (entry.value is Map) {
            final itemMap = toStringMap(entry.value);
            if (!itemMap.containsKey('id')) itemMap['id'] = entry.key.toString();
            rawItems.add(itemMap);
          }
        }
      } else {
        // Assume category-keyed map: { "CategoryName": [ ... ] or { "q1": {...} } }
        for (final entry in map.entries) {
          final catName = entry.key;
          final value = entry.value;

          if (value is List) {
            for (final item in value) {
              if (item is Map) {
                final itemMap = toStringMap(item);
                if (!itemMap.containsKey('category') ||
                    itemMap['category'].toString().isEmpty) {
                  itemMap['category'] = catName;
                }
                rawItems.add(itemMap);
              }
            }
          } else if (value is Map) {
            for (final qEntry in value.entries) {
              if (qEntry.value is Map) {
                final itemMap = toStringMap(qEntry.value);
                if (!itemMap.containsKey('id')) itemMap['id'] = qEntry.key.toString();
                if (!itemMap.containsKey('category') ||
                    itemMap['category'].toString().isEmpty) {
                  itemMap['category'] = catName;
                }
                rawItems.add(itemMap);
              }
            }
          }
        }
      }
    }

    for (int i = 0; i < rawItems.length; i++) {
      processedCount++;
      final raw = rawItems[i];
      final itemCategory =
          asString(raw['category'], defaultCategory ?? '').trim();
      final itemQuestion = asString(raw['question']).trim();
      String itemId = asString(raw['id']).trim();
      if (itemId.isEmpty) {
        itemId = IdGenerator.questionId();
      }

      final choicesMap = toStringMap(raw['choices']);

      // Validation
      final itemErrors = <String>[];
      if (itemCategory.isEmpty) {
        itemErrors.add('Category is missing or empty.');
      } else {
        final catErr = Validators.categoryName(itemCategory);
        if (catErr != null) itemErrors.add(catErr);
      }

      if (itemQuestion.isEmpty) {
        itemErrors.add('Question text is missing.');
      }

      if (choicesMap.length < 2) {
        itemErrors.add('Question must have at least 2 choices.');
      }

      final rawCorrect = asString(raw['correctAnswer']).trim().toUpperCase();
      if (rawCorrect.isEmpty) {
        itemErrors.add('Correct answer letter is missing.');
      } else if (!choicesMap.containsKey(rawCorrect) &&
          !choicesMap.containsKey(rawCorrect.toLowerCase())) {
        itemErrors.add(
            'Correct answer "$rawCorrect" is not present in choices (${choicesMap.keys.join(', ')}).');
      }

      if (itemErrors.isNotEmpty) {
        errors.add(ImportItemError(
          index: i + 1,
          questionId: itemId.isEmpty ? 'Item #${i + 1}' : itemId,
          message: itemErrors.join(' '),
        ));
      } else {
        final normalizedChoices = <String, String>{};
        choicesMap.forEach((k, v) {
          normalizedChoices[k.toUpperCase()] = asString(v).trim();
        });

        final model = QuestionModel(
          id: itemId,
          category: itemCategory,
          subcategory: asString(raw['subcategory']),
          difficulty:
              asString(raw['difficulty'], 'medium').toLowerCase(),
          question: itemQuestion,
          choices: normalizedChoices,
          correctAnswer: rawCorrect,
          explanation: asString(raw['explanation']),
          keywords: toStringList(raw['keywords']),
          status: ContentStatus.fromValue(raw['status']),
          createdAt: parseIso(raw['createdAt']) ?? DateTime.now(),
          updatedAt: DateTime.now(),
        );

        validQuestions.add(model);
      }
    }

    return QuestionImportResult(
      validQuestions: validQuestions,
      errors: errors,
      totalProcessed: processedCount,
    );
  }

  /// Converts a list of [QuestionModel] to formatted JSON string.
  static String exportToJson(List<QuestionModel> questions) {
    final list = questions.map((q) => q.toMap()).toList();
    return const JsonEncoder.withIndent('  ').convert(list);
  }
}
