import 'package:csc_app/core/helpers/question_selector.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/review_schedule_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  QuestionModel makeQuestion(String id) => QuestionModel.fromMap({
        'id': id,
        'category': 'General Information',
        'question': 'Question $id?',
        'choices': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
        'correctAnswer': 'A',
      });

  test('defers already-answered questions until unseen and weak topics are used', () {
    final questions = [
      makeQuestion('Q1'),
      makeQuestion('Q2'),
      makeQuestion('Q3'),
      makeQuestion('Q4'),
    ];

    // Q1 & Q2 are already answered; Q2 is also a weak topic.
    // Q3 & Q4 are unseen.
    final selected = QuestionSelector.select(
      available: questions,
      count: 3,
      completedIds: {'Q1', 'Q2'},
      weakTopicIds: {'Q2'},
      shuffle: false,
    );

    expect(selected.map((q) => q.id).toList(), ['Q2', 'Q3', 'Q4']);
  });

  test('reintroduces previously answered questions once unseen/weak are exhausted', () {
    final questions = [
      makeQuestion('Q1'),
      makeQuestion('Q2'),
      makeQuestion('Q3'),
    ];

    final selected = QuestionSelector.select(
      available: questions,
      count: 3,
      completedIds: {'Q1', 'Q2'},
      weakTopicIds: const {},
      shuffle: false,
    );

    expect(selected.map((q) => q.id).toList(), ['Q3', 'Q1', 'Q2']);
  });

  test('orders due weak topics before not-yet-due weak topics', () {
    final now = DateTime.utc(2026, 12, 1, 12);
    final questions = [
      makeQuestion('Q1'),
      makeQuestion('Q2'),
    ];

    final selected = QuestionSelector.select(
      available: questions,
      count: 2,
      completedIds: {'Q1', 'Q2'},
      weakTopicIds: {'Q1', 'Q2'},
      reviewSchedules: {
        'Q1': ReviewScheduleModel(
          questionId: 'Q1',
          userId: 'u1',
          intervalDays: 3,
          easeFactor: 2.5,
          repetitions: 1,
          nextReviewAt: now.add(const Duration(days: 2)),
        ),
        'Q2': ReviewScheduleModel(
          questionId: 'Q2',
          userId: 'u1',
          intervalDays: 0,
          easeFactor: 2.5,
          repetitions: 0,
          nextReviewAt: now.subtract(const Duration(hours: 1)),
        ),
      },
      shuffle: false,
      now: now,
    );

    expect(selected.map((q) => q.id).toList(), ['Q2', 'Q1']);
  });
}
