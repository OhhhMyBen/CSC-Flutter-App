import 'package:csc_app/models/leaderboard_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeaderboardModel (Monthly Rankings)', () {
    test('calculates Accuracy + Speed Bonus points correctly', () {
      expect(
        LeaderboardModel.calculateQuestionPoints(
          isCorrect: false,
          remainingSeconds: 25,
        ),
        0,
      );
      expect(
        LeaderboardModel.calculateQuestionPoints(
          isCorrect: true,
          remainingSeconds: 0,
        ),
        100,
      );
      expect(
        LeaderboardModel.calculateQuestionPoints(
          isCorrect: true,
          remainingSeconds: 20,
        ),
        140,
      );
      expect(
        LeaderboardModel.calculateQuestionPoints(
          isCorrect: true,
          remainingSeconds: 30,
        ),
        160,
      );
    });

    test('sorts by highest score, then accuracy, then fastest total time', () {
      final now = DateTime.utc(2026, 12, 10);
      final fastHigh = LeaderboardModel(
        uid: 'u1',
        displayName: 'Ana R.',
        accuracy: 90,
        bestMockScore: 90,
        completedExams: 1,
        updatedAt: now,
        monthKey: '2026-12',
        score: 5200,
        correctCount: 36,
        totalQuestions: 40,
        totalTimeSeconds: 380,
      );
      final slowTie = LeaderboardModel(
        uid: 'u2',
        displayName: 'Ben C.',
        accuracy: 90,
        bestMockScore: 90,
        completedExams: 1,
        updatedAt: now,
        monthKey: '2026-12',
        score: 5200,
        correctCount: 36,
        totalQuestions: 40,
        totalTimeSeconds: 450,
      );
      final lowerScore = LeaderboardModel(
        uid: 'u3',
        displayName: 'Cara L.',
        accuracy: 80,
        bestMockScore: 80,
        completedExams: 1,
        updatedAt: now,
        monthKey: '2026-12',
        score: 4600,
        correctCount: 32,
        totalQuestions: 40,
        totalTimeSeconds: 300,
      );

      final list = [lowerScore, slowTie, fastHigh]
        ..sort(LeaderboardModel.compareEntries);

      expect(list.map((e) => e.uid).toList(), ['u1', 'u2', 'u3']);
    });

    test('currentMonthKey formats yyyy-MM', () {
      expect(
        LeaderboardModel.currentMonthKey(DateTime(2026, 4, 9)),
        '2026-04',
      );
      expect(
        LeaderboardModel.currentMonthKey(DateTime(2026, 12, 10)),
        '2026-12',
      );
    });
  });
}
