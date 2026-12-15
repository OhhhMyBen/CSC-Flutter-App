import 'dart:math';

import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import 'streak_model.dart';

/// A privacy-safe monthly leaderboard row stored at `/leaderboard/{monthKey}/{uid}`.
///
/// Rankings reset every calendar month (`yyyy-MM`) and are driven by the
/// **Daily Quiz**: each day's quiz adds **Accuracy + Speed Bonus** points to
/// the user's monthly total. Missing a full calendar day deducts the
/// admin-configured [defaultMissedDayPenalty] per missed day (floored at 0).
class LeaderboardModel {
  const LeaderboardModel({
    required this.uid,
    required this.displayName,
    required this.accuracy,
    required this.bestMockScore,
    required this.completedExams,
    required this.updatedAt,
    this.monthKey = '',
    this.score = 0,
    this.correctCount = 0,
    this.totalQuestions = 40,
    this.totalTimeSeconds = 0,
    this.lastDailyQuizDate,
    this.daysCompleted = 0,
  });

  static const int questionLimit = 40;
  static const int secondsPerQuestion = 30;
  static const int feedbackDurationSeconds = 3;
  static const int basePoints = 100;
  static const int speedMultiplier = 2;
  static const int defaultMissedDayPenalty = 100;

  final String uid;

  /// Never a full name or email, e.g. "Juan C.".
  final String displayName;
  final double accuracy;
  final double bestMockScore;
  final int completedExams;
  final DateTime updatedAt;

  /// Month bucket in `yyyy-MM` format (local time), e.g. `2026-12`.
  final String monthKey;

  /// Accumulated monthly score (after any applied missed-day penalties).
  final int score;
  final int correctCount;
  final int totalQuestions;
  final int totalTimeSeconds;

  /// Local calendar date (`yyyy-MM-dd`) of the user's latest Daily Quiz.
  final String? lastDailyQuizDate;

  /// Number of Daily Quizzes completed in [monthKey].
  final int daysCompleted;

  /// Returns `yyyy-MM` for [dt] (UTC values use fixed UTC+8 canonical time).
  static String currentMonthKey([DateTime? dt]) {
    final ref = dt ?? DateTime.now().toUtc();
    final canonical = ref.isUtc ? ref.add(const Duration(hours: 8)) : ref;
    final y = canonical.year.toString().padLeft(4, '0');
    final m = canonical.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static DateTime? _parseDateOnly(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }

  static DateTime _localDateOnly(DateTime dt) {
    final canonical = dt.isUtc ? dt.add(const Duration(hours: 8)) : dt;
    return DateTime.utc(canonical.year, canonical.month, canonical.day);
  }

  /// Calculates points for one question in the 30s Daily Quiz.
  static int calculateQuestionPoints({
    required bool isCorrect,
    required int remainingSeconds,
  }) {
    if (!isCorrect) return 0;
    final clamped = remainingSeconds.clamp(0, secondsPerQuestion);
    return basePoints + (clamped * speedMultiplier);
  }

  bool isCompletedToday([DateTime? now]) =>
      lastDailyQuizDate == StreakModel.formatDate(now ?? DateTime.now());

  /// Number of full calendar days missed between [lastDailyQuizDate] and [now].
  ///
  /// Completing yesterday (`diff == 1`) or today (`diff == 0`) yields `0`.
  int missedDaysAt([DateTime? now]) {
    final last = _parseDateOnly(lastDailyQuizDate);
    if (last == null) return 0;
    final today = _localDateOnly(now ?? DateTime.now());
    final diff = today.difference(last).inDays;
    if (diff <= 1) return 0;
    return diff - 1;
  }

  /// Returns the effective monthly score after subtracting missed-day penalties.
  int effectiveScoreAt({
    required int missedDayPenalty,
    DateTime? now,
  }) {
    final missed = missedDaysAt(now);
    final penalty = missed * max<int>(0, missedDayPenalty);
    return max<int>(0, score - penalty);
  }

  /// Applies today's Daily Quiz results onto this entry (or starts a fresh one
  /// if [lastDailyQuizDate] is null), deducting any missed-day penalty first.
  ({LeaderboardModel entry, int penaltyApplied}) applyDailyQuiz({
    required String uid,
    required String displayName,
    required String monthKey,
    required int todayScore,
    required int todayCorrect,
    required int todayTotal,
    required int todayTimeSeconds,
    required int missedDayPenalty,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final todayStr = StreakModel.formatDate(ref);
    final missed = missedDaysAt(ref);
    final penalty = missed * max<int>(0, missedDayPenalty);
    final baseScore = max<int>(0, score - penalty);
    final newScore = baseScore + todayScore;

    final newCorrect = correctCount + todayCorrect;
    final newTotal = totalQuestions + todayTotal;
    final newAccuracy =
        newTotal > 0 ? (newCorrect / newTotal) * 100.0 : 0.0;
    final todayAccuracy =
        todayTotal > 0 ? (todayCorrect / todayTotal) * 100.0 : 0.0;

    final updated = LeaderboardModel(
      uid: uid,
      displayName: displayName,
      monthKey: monthKey,
      score: newScore,
      correctCount: newCorrect,
      totalQuestions: newTotal,
      accuracy: newAccuracy,
      bestMockScore: max(bestMockScore, todayAccuracy),
      completedExams: completedExams + 1,
      totalTimeSeconds: totalTimeSeconds + todayTimeSeconds,
      lastDailyQuizDate: todayStr,
      daysCompleted: daysCompleted + 1,
      updatedAt: ref.toUtc(),
    );
    return (entry: updated, penaltyApplied: penalty);
  }

  /// Comparator sorting highest [score], then [accuracy], then fastest time.
  static int compareEntries(LeaderboardModel a, LeaderboardModel b) {
    final scoreCmp = b.score.compareTo(a.score);
    if (scoreCmp != 0) return scoreCmp;
    final accCmp = b.accuracy.compareTo(a.accuracy);
    if (accCmp != 0) return accCmp;
    final timeCmp = a.totalTimeSeconds.compareTo(b.totalTimeSeconds);
    if (timeCmp != 0) return timeCmp;
    return a.updatedAt.compareTo(b.updatedAt);
  }

  /// Comparator using live missed-day penalties for leaderboard display.
  static int compareEffectiveEntries(
    LeaderboardModel a,
    LeaderboardModel b, {
    required int missedDayPenalty,
    DateTime? now,
  }) {
    final aScore =
        a.effectiveScoreAt(missedDayPenalty: missedDayPenalty, now: now);
    final bScore =
        b.effectiveScoreAt(missedDayPenalty: missedDayPenalty, now: now);
    final scoreCmp = bScore.compareTo(aScore);
    if (scoreCmp != 0) return scoreCmp;
    final accCmp = b.accuracy.compareTo(a.accuracy);
    if (accCmp != 0) return accCmp;
    final timeCmp = a.totalTimeSeconds.compareTo(b.totalTimeSeconds);
    if (timeCmp != 0) return timeCmp;
    return a.updatedAt.compareTo(b.updatedAt);
  }

  factory LeaderboardModel.fromMap(Map<String, dynamic> map, {String? uid}) {
    final serverEpoch = map['serverUpdatedAt'];
    String? serverDate;
    if (serverEpoch is num && serverEpoch > 0) {
      final serverUtc =
          DateTime.fromMillisecondsSinceEpoch(serverEpoch.toInt(), isUtc: true);
      serverDate = StreakModel.formatDate(serverUtc);
    }
    final rawLastDate = asString(map['lastDailyQuizDate']);
    final effectiveLastDate =
        serverDate ?? (rawLastDate.isEmpty ? null : rawLastDate);
    return LeaderboardModel(
      uid: asString(map['uid'], uid ?? ''),
      displayName: asString(map['displayName'], 'Reviewer'),
      accuracy: asDouble(map['accuracy']),
      bestMockScore: asDouble(map['bestMockScore']),
      completedExams: asInt(map['completedExams']),
      updatedAt: parseIso(map['updatedAt']) ?? nowUtc(),
      monthKey: asString(map['monthKey']),
      score: asInt(map['score']),
      correctCount: asInt(map['correctCount']),
      totalQuestions: asInt(map['totalQuestions'], 0),
      totalTimeSeconds: asInt(map['totalTimeSeconds']),
      lastDailyQuizDate: effectiveLastDate,
      daysCompleted: asInt(map['daysCompleted']),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'accuracy': accuracy,
        'bestMockScore': bestMockScore,
        'completedExams': completedExams,
        'updatedAt': updatedAt.toIsoUtc(),
        if (monthKey.isNotEmpty) 'monthKey': monthKey,
        'score': score,
        'correctCount': correctCount,
        'totalQuestions': totalQuestions,
        'totalTimeSeconds': totalTimeSeconds,
        if (lastDailyQuizDate != null) 'lastDailyQuizDate': lastDailyQuizDate,
        'daysCompleted': daysCompleted,
      };
}
