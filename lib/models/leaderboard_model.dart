import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

/// A privacy-safe monthly leaderboard row stored at `/leaderboard/{monthKey}/{uid}`.
///
/// Rankings reset every calendar month (`yyyy-MM`) and are scored by
/// **Accuracy + Speed Bonus**: each correct answer earns [basePoints] (100)
/// plus `remainingSeconds * [speedMultiplier]` (up to +60 for a 30s question).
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
  });

  static const int questionLimit = 40;
  static const int secondsPerQuestion = 30;
  static const int feedbackDurationSeconds = 3;
  static const int basePoints = 100;
  static const int speedMultiplier = 2;

  final String uid;

  /// Never a full name or email, e.g. "Juan C.".
  final String displayName;
  final double accuracy;
  final double bestMockScore;
  final int completedExams;
  final DateTime updatedAt;

  /// Month bucket in `yyyy-MM` format (local time), e.g. `2026-12`.
  final String monthKey;

  /// Total Accuracy + Speed Bonus score for the monthly ranked challenge.
  final int score;
  final int correctCount;
  final int totalQuestions;
  final int totalTimeSeconds;

  /// Returns `yyyy-MM` for [dt] (defaults to local `DateTime.now()`).
  static String currentMonthKey([DateTime? dt]) {
    final local = (dt ?? DateTime.now()).toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// Calculates points for one question in the 30s Ranked Challenge.
  static int calculateQuestionPoints({
    required bool isCorrect,
    required int remainingSeconds,
  }) {
    if (!isCorrect) return 0;
    final clamped = remainingSeconds.clamp(0, secondsPerQuestion);
    return basePoints + (clamped * speedMultiplier);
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

  factory LeaderboardModel.fromMap(Map<String, dynamic> map, {String? uid}) {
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
      totalQuestions: asInt(map['totalQuestions'], questionLimit),
      totalTimeSeconds: asInt(map['totalTimeSeconds']),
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
      };
}
