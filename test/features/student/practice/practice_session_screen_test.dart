import 'package:csc_app/features/student/practice/practice_session_screen.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final question = QuestionModel.fromMap({
    'question':
        'According to the Constitution, where does sovereignty reside?',
    'choices': {
      'A': 'The President',
      'B': 'The people',
      'C': 'The Legislative Branch',
      'D': 'The Supreme Court',
    },
    'correctAnswer': 'B',
    'explanation': 'Sovereignty resides in the people.',
    'subcategory': 'Philippine Constitution',
  }, id: 'GI000001', category: 'General Information');

  testWidgets(
      'shows session question count, subcategory chip, and question content',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          questions: [question],
          category: 'General Information',
          subcategory: 'Philippine Constitution',
        ),
      ),
    );

    expect(find.text('Question 1 of 1'), findsOneWidget);
    expect(find.text('1 question'), findsOneWidget);
    expect(find.text('General Information (Philippine Constitution)'),
        findsOneWidget);
    expect(find.text('Philippine Constitution'), findsWidgets);
    expect(
      find.text(
          'According to the Constitution, where does sovereignty reside?'),
      findsOneWidget,
    );
    expect(find.text('The people'), findsOneWidget);
    expect(find.text('B) The people'), findsNothing);
    expect(find.text('• The people'), findsNothing);
  });

  testWidgets('selects answer, auto-checks, and reveals explanation',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          questions: [question],
          category: 'General Information',
        ),
      ),
    );

    // Explanation is not visible initially
    expect(find.text('Explanation'), findsNothing);

    // Select choice B — automatically checked without a manual Check Answer button
    await tester.tap(find.text('The people'));
    await tester.pump();

    expect(find.text('Check Answer'), findsNothing);
    expect(find.text('Explanation'), findsOneWidget);
    expect(find.text('Sovereignty resides in the people.'), findsOneWidget);
  });

  testWidgets('finishes practice session and shows summary dialog',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          questions: [question],
          category: 'General Information',
        ),
      ),
    );

    // Select choice B
    await tester.tap(find.text('The people'));
    await tester.pump();

    // Tap Finish button
    expect(find.text('Finish'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    // Summary dialog should appear
    expect(find.text('Practice Complete'), findsOneWidget);
    expect(find.text('Score: 1 / 1 (100.0%)'), findsOneWidget);
    expect(find.text('Correct Answers: 1'), findsOneWidget);
    expect(find.text('Review Answers'), findsOneWidget);
    expect(find.text('Return to Setup'), findsOneWidget);

    // Tap Review Answers
    await tester.tap(find.text('Review Answers'));
    await tester.pumpAndSettle();

    // Dialog should be dismissed and question screen remains
    expect(find.text('Practice Complete'), findsNothing);
    expect(find.text('Explanation'), findsOneWidget);
  });
}
