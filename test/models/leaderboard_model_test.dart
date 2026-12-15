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

    test('accumulates daily quiz points and deducts missed-day penalties', () {
      final day1 = DateTime(2026, 12, 10, 9, 0);
      final day2 = DateTime(2026, 12, 11, 10, 0);
      final day4 = DateTime(2026, 12, 13, 12, 0); // missed Dec 12 (1 day)

      final initial = LeaderboardModel(
        uid: 'u1',
        displayName: 'Ana R.',
        accuracy: 0,
        bestMockScore: 0,
        completedExams: 0,
        updatedAt: day1.toUtc(),
        monthKey: '2026-12',
        totalQuestions: 0,
      );

      // Day 1: earn 500 pts
      final r1 = initial.applyDailyQuiz(
        uid: 'u1',
        displayName: 'Ana R.',
        monthKey: '2026-12',
        todayScore: 500,
        todayCorrect: 4,
        todayTotal: 5,
        todayTimeSeconds: 60,
        missedDayPenalty: 100,
        now: day1,
      );
      expect(r1.penaltyApplied, 0);
      expect(r1.entry.score, 500);
      expect(r1.entry.daysCompleted, 1);
      expect(r1.entry.isCompletedToday(day1), isTrue);

      // Day 2 (consecutive): no penalty, +300 -> 800 pts
      final r2 = r1.entry.applyDailyQuiz(
        uid: 'u1',
        displayName: 'Ana R.',
        monthKey: '2026-12',
        todayScore: 300,
        todayCorrect: 3,
        todayTotal: 5,
        todayTimeSeconds: 50,
        missedDayPenalty: 100,
        now: day2,
      );
      expect(r2.penaltyApplied, 0);
      expect(r2.entry.score, 800);
      expect(r2.entry.daysCompleted, 2);

      // Day 4 (missed Dec 12 = 1 missed day): live effective score is 700
      expect(r2.entry.missedDaysAt(day4), 1);
      expect(r2.entry.effectiveScoreAt(missedDayPenalty: 100, now: day4), 700);

      // Taking quiz on Day 4 applies -100 penalty then adds +200 -> 900 pts
      final r4 = r2.entry.applyDailyQuiz(
        uid: 'u1',
        displayName: 'Ana R.',
        monthKey: '2026-12',
        todayScore: 200,
        todayCorrect: 2,
        todayTotal: 5,
        todayTimeSeconds: 70,
        missedDayPenalty: 100,
        now: day4,
      );
      expect(r4.penaltyApplied, 100);
      expect(r4.entry.score, 900);
      expect(r4.entry.daysCompleted, 3);
      expect(r4.entry.effectiveScoreAt(missedDayPenalty: 5000, now: day4), 900);
    });

    test('missed-day penalty floors score at 0', () {
      final entry = LeaderboardModel(
        uid: 'u1',
        displayName: 'Ben C.',
        accuracy: 50,
        bestMockScore: 50,
        completedExams: 1,
        updatedAt: DateTime.utc(2026, 12, 10),
        monthKey: '2026-12',
        score: 50,
        lastDailyQuizDate: '2026-12-10',
        daysCompleted: 1,
      );
      final day14 = DateTime(2026, 12, 14); // 3 missed days
      expect(entry.missedDaysAt(day14), 3);
      expect(entry.effectiveScoreAt(missedDayPenalty: 500, now: day14), 0);
    });

    test('prefers Firebase serverUpdatedAt over spoofed lastDailyQuizDate', () {
      // Server time: 2026-12-15T06:00:00Z -> 2026-12-15 14:00 UTC+8
      final serverEpoch = DateTime.utc(2026, 12, 15, 6, 0).millisecondsSinceEpoch;
      final parsed = LeaderboardModel.fromMap({
        'uid': 'u1',
        'displayName': 'Ana R.',
        'score': 500,
        'lastDailyQuizDate': '2099-01-01', // spoofed client date
        'serverUpdatedAt': serverEpoch,
      });
      expect(parsed.lastDailyQuizDate, '2026-12-15');
    });
  });
}
