import 'package:csc_app/models/streak_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StreakModel (TikTok-style 3-day unlock)', () {
    test('takes 3 consecutive days to unlock Day 1 and increments daily', () {
      final day1 = DateTime(2026, 12, 10, 9, 0);
      final day2 = DateTime(2026, 12, 11, 14, 0);
      final day3 = DateTime(2026, 12, 12, 8, 0);
      final day4 = DateTime(2026, 12, 13, 20, 0);
      final day5 = DateTime(2026, 12, 14, 10, 0);

      var streak = const StreakModel();
      expect(streak.streakCountAt(day1), 0);
      expect(streak.unlockProgressAt(day1), 0);

      // Day 1: locked (1/3)
      streak = streak.recordQuizCompletion(day1);
      expect(streak.consecutiveDays, 1);
      expect(streak.unlockProgressAt(day1), 1);
      expect(streak.isUnlockedAt(day1), isFalse);
      expect(streak.streakCountAt(day1), 0);
      expect(streak.isCompletedToday(day1), isTrue);

      // Same day second quiz: idempotent
      final sameDay = streak.recordQuizCompletion(DateTime(2026, 12, 10, 21, 0));
      expect(sameDay.consecutiveDays, 1);
      expect(sameDay.streakCountAt(day1), 0);

      // Day 2: locked (2/3)
      streak = streak.recordQuizCompletion(day2);
      expect(streak.consecutiveDays, 2);
      expect(streak.unlockProgressAt(day2), 2);
      expect(streak.isUnlockedAt(day2), isFalse);
      expect(streak.streakCountAt(day2), 0);

      // Day 3: unlocked -> Streak Day 1!
      streak = streak.recordQuizCompletion(day3);
      expect(streak.consecutiveDays, 3);
      expect(streak.unlockProgressAt(day3), 3);
      expect(streak.isUnlockedAt(day3), isTrue);
      expect(streak.streakCountAt(day3), 1);
      expect(streak.longestStreak, 1);

      // Day 4 -> Streak Day 2
      streak = streak.recordQuizCompletion(day4);
      expect(streak.streakCountAt(day4), 2);
      expect(streak.longestStreak, 2);

      // Day 5 -> Streak Day 3
      streak = streak.recordQuizCompletion(day5);
      expect(streak.streakCountAt(day5), 3);
      expect(streak.longestStreak, 3);
    });

    test('resets to 0 when a full calendar day is missed and restarts at 1/3',
        () {
      var streak = const StreakModel();
      streak = streak.recordQuizCompletion(DateTime(2026, 12, 10));
      streak = streak.recordQuizCompletion(DateTime(2026, 12, 11));
      streak = streak.recordQuizCompletion(DateTime(2026, 12, 12));
      expect(streak.streakCountAt(DateTime(2026, 12, 12)), 1);

      // Still alive on Dec 13 before taking a quiz
      expect(streak.streakCountAt(DateTime(2026, 12, 13)), 1);

      // Missed Dec 13 -> by Dec 14 streak is broken (0)
      final dec14 = DateTime(2026, 12, 14);
      expect(streak.streakCountAt(dec14), 0);
      expect(streak.unlockProgressAt(dec14), 0);
      expect(streak.isUnlockedAt(dec14), isFalse);

      // Completing a quiz on Dec 14 restarts progress at 1/3, preserving longest
      streak = streak.recordQuizCompletion(dec14);
      expect(streak.consecutiveDays, 1);
      expect(streak.unlockProgressAt(dec14), 1);
      expect(streak.streakCountAt(dec14), 0);
      expect(streak.longestStreak, 1);
    });

    test('serializes and deserializes cleanly via JSON', () {
      const original = StreakModel(
        consecutiveDays: 4,
        lastActiveDate: '2026-12-13',
        longestStreak: 2,
      );
      final roundTripped = StreakModel.fromJson(original.toJson());
      expect(roundTripped.consecutiveDays, 4);
      expect(roundTripped.lastActiveDate, '2026-12-13');
      expect(roundTripped.longestStreak, 2);
    });

    test('prefers Firebase serverUpdatedAt over spoofed lastActiveDate', () {
      // Server time: 2026-12-15T06:00:00Z -> 2026-12-15 14:00 UTC+8
      final serverEpoch = DateTime.utc(2026, 12, 15, 6, 0).millisecondsSinceEpoch;
      final parsed = StreakModel.fromMap({
        'consecutiveDays': 3,
        'lastActiveDate': '2099-01-01', // spoofed client date
        'longestStreak': 1,
        'serverUpdatedAt': serverEpoch,
      });
      expect(parsed.lastActiveDate, '2026-12-15');
    });
  });
}
