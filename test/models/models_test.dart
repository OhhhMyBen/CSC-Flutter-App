import 'package:csc_app/models/category_model.dart';
import 'package:csc_app/models/content_status.dart';
import 'package:csc_app/models/exam_result_model.dart';
import 'package:csc_app/models/exam_session_model.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/question_report_model.dart';
import 'package:csc_app/models/registration_code_model.dart';
import 'package:csc_app/models/review_schedule_model.dart';
import 'package:csc_app/models/user_model.dart';
import 'package:csc_app/models/weak_topic_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserModel', () {
    test('round-trips and fails closed for unknown status/role', () {
      final user = UserModel.fromMap({
        'firstName': 'Juan',
        'middleName': 'Dela',
        'lastName': 'Cruz',
        'email': 'juan@gmail.com',
        'username': 'juancruz',
        'role': 'student',
        'status': 'active',
      }, id: 'uid1');
      expect(user.id, 'uid1');
      expect(user.fullName, 'Juan Dela Cruz');
      expect(user.displayName, 'Juan C.');
      expect(user.isActive, isTrue);
      expect(UserModel.fromMap(user.toMap()).email, 'juan@gmail.com');

      final weird = UserModel.fromMap({'role': 'superuser', 'status': '???'});
      expect(weird.role, UserRole.student);
      expect(weird.status, AccountStatus.inactive);
      expect(
          UserModel.fromMap({'status': 'banned'}).status, AccountStatus.banned);
      expect(UserModel.fromMap({'role': 'admin'}).isAdmin, isTrue);
    });
  });

  group('QuestionModel', () {
    test('parses minimal legacy data (optional fields absent)', () {
      final q = QuestionModel.fromMap({
        'question': 'Capital of the Philippines?',
        'choices': {'a': 'Cebu', 'B': 'Manila', 'C': 'Davao', 'D': 'Baguio'},
        'correctAnswer': 'b',
      }, id: 'GI000001', category: 'General Information');
      expect(q.id, 'GI000001');
      expect(q.category, 'General Information');
      expect(q.difficulty, 'medium');
      expect(q.status, ContentStatus.active);
      expect(q.keywords, isEmpty);
      expect(q.choices.keys, containsAll(['A', 'B', 'C', 'D']));
      expect(q.correctAnswer, 'B');
      expect(q.isCorrect('b'), isTrue);
      expect(q.isCorrect('A'), isFalse);
      expect(q.isCorrect(null), isFalse);
      expect(q.orderedChoiceKeys, ['A', 'B', 'C', 'D']);
    });

    test('parses a question from its category node and nested keyword arrays',
        () {
      final q = QuestionModel.fromMap({
        'question': 'Which number is even?',
        'choices': {'A': '3', 'B': '8', 'C': '5', 'D': '7'},
        'correctAnswer': 'B',
        'explanation': 'Eight is divisible by two.',
        'keywords': {
          'concepts': ['even numbers'],
          'search': ['divisible by two'],
        },
      }, id: 'NA000001', category: 'Numerical Ability');

      expect(q.id, 'NA000001');
      expect(q.category, 'Numerical Ability');
      expect(q.question, 'Which number is even?');
      expect(q.orderedChoiceKeys, ['A', 'B', 'C', 'D']);
      expect(q.choices['B'], '8');
      expect(q.correctAnswer, 'B');
      expect(q.explanation, 'Eight is divisible by two.');
      expect(q.keywords, ['even numbers', 'divisible by two']);
    });

    test('uses the parent category for questions stored under that category',
        () {
      final q = QuestionModel.fromMap({
        'category': 'GI',
        'question': 'Question text',
        'choices': {'A': 'One', 'B': 'Two'},
        'correctAnswer': 'A',
      }, id: 'GI000001', category: 'General Information');

      expect(q.category, 'General Information');
    });

    test('round-trips through toMap', () {
      final q = QuestionModel.fromMap({
        'id': 'VA000002',
        'category': 'Verbal Ability',
        'subcategory': 'Grammar',
        'difficulty': 'hard',
        'question': 'Pick the right word',
        'choices': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
        'correctAnswer': 'C',
        'explanation': 'Because',
        'keywords': ['grammar', 'word'],
        'status': 'inactive',
      });
      final again = QuestionModel.fromMap(q.toMap());
      expect(again.keywords, ['grammar', 'word']);
      expect(again.status, ContentStatus.inactive);
      expect(again.explanation, 'Because');
    });
  });

  group('CategoryModel', () {
    test('uses name as id fallback and parses status', () {
      final c =
          CategoryModel.fromMap({'name': 'Numerical Ability', 'order': '2'});
      expect(c.id, 'Numerical Ability');
      expect(c.order, 2);
      expect(c.isActive, isTrue);
    });
  });

  group('ExamSessionModel', () {
    test('round-trips through JSON for local persistence', () {
      final session = ExamSessionModel.fromMap({
        'sessionId': 's1',
        'userId': 'u1',
        'mode': 'mock',
        'category': 'General Information',
        'questionIds': ['GI1', 'GI2', 'GI3'],
        'currentIndex': 1,
        'answers': {'GI1': 'B'},
        'completed': false,
      });
      final restored = ExamSessionModel.fromJson(session.toJson());
      expect(restored.mode, ExamMode.mock);
      expect(restored.questionIds, ['GI1', 'GI2', 'GI3']);
      expect(restored.answers, {'GI1': 'B'});
      expect(restored.currentIndex, 1);
      expect(restored.total, 3);
    });
  });

  group('ExamResultModel', () {
    test('round-trips answers', () {
      final result = ExamResultModel.fromMap({
        'userId': 'u1',
        'mode': 'practice',
        'category': 'X',
        'totalQuestions': 2,
        'correctAnswers': 1,
        'wrongAnswers': 1,
        'unanswered': 0,
        'accuracy': 50,
        'timeUsedSeconds': 30,
        'answers': {
          'Q1': {'selected': 'A', 'correct': true},
          'Q2': {'selected': 'C', 'correct': false},
        },
      }, id: 'r1');
      final again = ExamResultModel.fromMap(result.toMap());
      expect(again.id, 'r1');
      expect(again.accuracy, 50);
      expect(again.answers['Q1']!.correct, isTrue);
      expect(again.answers['Q2']!.selected, 'C');
    });
  });

  group('WeakTopicModel', () {
    const base = WeakTopicModel(
      questionId: 'Q1',
      category: 'C',
      subcategory: 'S',
      wrongCount: 0,
      correctCount: 0,
      consecutiveCorrect: 0,
      mastered: false,
    );

    test('wrong answers increment wrongCount and reset mastery', () {
      final t = base.recordWrong();
      expect(t.wrongCount, 1);
      expect(t.mastered, isFalse);
      expect(t.lastWrongAt, isNotNull);
    });

    test('mastered after threshold consecutive correct answers', () {
      var t = base.recordWrong();
      t = t.recordCorrect(threshold: 2);
      expect(t.mastered, isFalse);
      expect(t.correctCount, 1);
      t = t.recordCorrect(threshold: 2);
      expect(t.mastered, isTrue);
      expect(t.consecutiveCorrect, 2);
    });

    test('a wrong answer breaks the streak', () {
      var t = base.recordWrong().recordCorrect(threshold: 2);
      t = t.recordWrong();
      expect(t.consecutiveCorrect, 0);
      t = t.recordCorrect(threshold: 2);
      expect(t.mastered, isFalse);
    });

    test('threshold is configurable', () {
      var t = base.recordWrong();
      t = t.recordCorrect(threshold: 1);
      expect(t.mastered, isTrue);
    });
  });

  group('RegistrationCodeModel', () {
    test('only unused, non-expired codes are redeemable', () {
      RegistrationCodeModel build(Map<String, dynamic> m) =>
          RegistrationCodeModel.fromMap({'code': 'C', 'createdBy': 'a', ...m});
      expect(build({'status': 'unused'}).isRedeemable, isTrue);
      expect(build({'status': 'used'}).isRedeemable, isFalse);
      expect(build({'status': 'disabled'}).isRedeemable, isFalse);
      expect(build({'status': 'expired'}).isRedeemable, isFalse);
      expect(build({'status': 'garbage'}).isRedeemable, isFalse);
      expect(
        build({
          'status': 'unused',
          'expiresAt': DateTime.now()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
        }).isRedeemable,
        isFalse,
      );
    });
  });

  group('QuestionReportModel', () {
    test('parses type/status with safe fallbacks', () {
      final r = QuestionReportModel.fromMap({
        'type': 'Spelling/Grammar',
        'status': 'resolved',
      });
      expect(r.type, ReportType.spellingGrammar);
      expect(r.status, ReportStatus.resolved);
      final fallback =
          QuestionReportModel.fromMap({'type': '??', 'status': '??'});
      expect(fallback.type, ReportType.other);
      expect(fallback.status, ReportStatus.pending);
    });
  });

  group('ReviewScheduleModel', () {
    final start = DateTime.utc(2026, 1, 1);
    final base = ReviewScheduleModel(
      questionId: 'Q',
      userId: 'u',
      intervalDays: 0,
      easeFactor: 2.5,
      repetitions: 0,
      nextReviewAt: start,
    );

    test('follows 1, 3, 7, 14, 30 day ladder and caps at 30', () {
      final expected = [1, 3, 7, 14, 30, 30];
      var s = base;
      for (final days in expected) {
        s = s.afterReview(correct: true, now: start);
        expect(s.intervalDays, days);
        expect(s.nextReviewAt, start.add(Duration(days: days)));
      }
    });

    test('wrong answer is due the same day and resets repetitions', () {
      var s = base.afterReview(correct: true, now: start);
      s = s.afterReview(correct: false, now: start);
      expect(s.repetitions, 0);
      expect(s.nextReviewAt, start);
    });
  });
}
