import 'package:csc_app/models/activation_key_model.dart';
import 'package:csc_app/models/exam_session_history_model.dart';
import 'package:csc_app/models/tracked_question_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivationKeyModel', () {
    test('parses active/unclaimed key map', () {
      final map = {
        'createdAt': '2026-06-11',
        'key': 'CSC-2026-1AAH8OY4',
        'used': false,
        'usedBy': '',
        'usedDate': ''
      };

      final model = ActivationKeyModel.fromMap(map);
      expect(model.key, 'CSC-2026-1AAH8OY4');
      expect(model.used, isFalse);
      expect(model.isRedeemable, isTrue);
      expect(model.createdAt, '2026-06-11');
    });

    test('parses claimed key map', () {
      final map = {
        'createdAt': '2026-06-11',
        'key': 'CSC-2026-84OUEY2W',
        'used': true,
        'usedBy': 'iccasour',
        'usedDate': '2026-06-30'
      };

      final model = ActivationKeyModel.fromMap(map);
      expect(model.key, 'CSC-2026-84OUEY2W');
      expect(model.used, isTrue);
      expect(model.usedBy, 'iccasour');
      expect(model.isRedeemable, isFalse);
    });
  });

  group('TrackedQuestionModel', () {
    test('parses tracked question item with keywords concepts', () {
      final map = {
        'correctAnswer': 'B',
        'explanation': 'The due process clause guarantees life, liberty, or property.',
        'id': 'GI000002',
        'isCorrect': true,
        'keywords': {
          'concepts': ['Due Process', 'Bill of Rights'],
          'search': ['due process clause philippines']
        },
        'question': 'Under Article III, Section 1...',
        'userSelection': 'B'
      };

      final q = TrackedQuestionModel.fromMap(map);
      expect(q.id, 'GI000002');
      expect(q.isCorrect, isTrue);
      expect(q.userSelection, 'B');
      expect(q.explanation, contains('due process'));
      expect(q.keywords, isNotNull);
    });
  });

  group('ExamSessionHistoryModel', () {
    test('parses full session history record with nested tracked questions', () {
      final map = {
        'category': 'General Information',
        'correctCount': 3,
        'finalScore': 3,
        'sessionId': '-OwNri1Myt8e-i7YpZnF',
        'timestamp': '2026-06-30T22:11:27.521294',
        'totalQuestionsCount': 20,
        'userIdentifier': 'iccasour',
        'wrongCount': 17,
        'questionsTracked': {
          'GI000002': {
            'correctAnswer': 'B',
            'explanation': 'Explanation text',
            'id': 'GI000002',
            'isCorrect': true,
            'question': 'Question text',
            'userSelection': 'B'
          }
        }
      };

      final history = ExamSessionHistoryModel.fromMap(map);
      expect(history.sessionId, '-OwNri1Myt8e-i7YpZnF');
      expect(history.userIdentifier, 'iccasour');
      expect(history.correctCount, 3);
      expect(history.questionsTracked.length, 1);
      expect(history.questionsTracked['GI000002']?.isCorrect, isTrue);
    });
  });
}
