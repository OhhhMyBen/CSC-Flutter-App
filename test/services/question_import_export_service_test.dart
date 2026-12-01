import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/services/question_import_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuestionImportExportService', () {
    test('parses single array of questions', () {
      const jsonStr = '''
[
  {
    "id": "GI001",
    "category": "General Information",
    "subcategory": "Constitution",
    "difficulty": "easy",
    "question": "Under Article III Section 1, no person shall be deprived of life, liberty or property without what?",
    "choices": {
      "A": "Right to travel",
      "B": "Due process of law",
      "C": "Writ of habeas corpus",
      "D": "Self defense"
    },
    "correctAnswer": "B",
    "explanation": "Due process clause protects rights.",
    "keywords": ["Due Process", "Article III"]
  }
]
''';

      final result = QuestionImportExportService.parseJson(jsonStr);

      expect(result.totalProcessed, 1);
      expect(result.hasErrors, isFalse);
      expect(result.validQuestions.length, 1);

      final q = result.validQuestions.first;
      expect(q.id, 'GI001');
      expect(q.category, 'General Information');
      expect(q.correctAnswer, 'B');
      expect(q.choices['B'], 'Due process of law');
      expect(q.keywords, contains('Due Process'));
    });

    test('parses legacy questionsTracked history structure', () {
      const jsonStr = '''
{
  "questionsTracked": {
    "GI000002": {
      "id": "GI000002",
      "category": "General Information",
      "question": "Under Article III, Section 1 of the Constitution...",
      "choices": {
        "A": "Warrant",
        "B": "Due process of law",
        "C": "Bail",
        "D": "Pardon"
      },
      "correctAnswer": "B",
      "explanation": "Due process clause guarantees freedom.",
      "keywords": {
        "concepts": ["Due Process", "Bill of Rights"],
        "search": ["due process clause philippines"]
      }
    }
  }
}
''';

      final result = QuestionImportExportService.parseJson(jsonStr);

      expect(result.totalProcessed, 1);
      expect(result.hasErrors, isFalse);
      expect(result.validQuestions.first.id, 'GI000002');
      expect(result.validQuestions.first.keywords, contains('Due Process'));
      expect(result.validQuestions.first.keywords, contains('due process clause philippines'));
    });

    test('validates bad items and records item errors', () {
      const badJson = '''
[
  {
    "id": "BAD001",
    "category": "",
    "question": "Missing category and choices?",
    "choices": { "A": "Only one choice" },
    "correctAnswer": "Z"
  }
]
''';

      final result = QuestionImportExportService.parseJson(badJson);

      expect(result.totalProcessed, 1);
      expect(result.hasErrors, isTrue);
      expect(result.validQuestions, isEmpty);
      expect(result.errors.first.message, contains('Category is missing'));
      expect(result.errors.first.message, contains('at least 2 choices'));
    });

    test('exports questions list to indented JSON string', () {
      final questions = [
        QuestionModel.fromMap({
          'id': 'Q1',
          'category': 'Math',
          'question': 'What is 2+2?',
          'choices': {'A': '3', 'B': '4', 'C': '5', 'D': '6'},
          'correctAnswer': 'B',
        })
      ];

      final jsonOutput = QuestionImportExportService.exportToJson(questions);
      expect(jsonOutput, contains('"id": "Q1"'));
      expect(jsonOutput, contains('"correctAnswer": "B"'));
    });
  });
}
