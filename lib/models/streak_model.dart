import 'dart:convert';

import '../core/helpers/map_parsing.dart';

/// Tracks a user's TikTok-style daily quiz streak.
///
/// Completing at least one quiz (Practice or Mock Exam) on a calendar day
/// increments [consecutiveDays]. It takes [daysToUnlock] (3) consecutive days
/// to unlock Streak Day 1; each consecutive day after that adds 1 to the
/// displayed streak (`1, 2, 3, ...`). Missing a full calendar day resets the
/// streak back to 0.
class StreakModel {
  const StreakModel({
    this.consecutiveDays = 0,
    this.lastActiveDate,
    this.longestStreak = 0,
  });

  static const int daysToUnlock = 3;

  final int consecutiveDays;

  /// Local calendar date of the most recent completed quiz (`yyyy-MM-dd`).
  final String? lastActiveDate;

  final int longestStreak;

  /// Formats a [DateTime] as a canonical `yyyy-MM-dd` string.
  ///
  /// UTC timestamps (e.g. from Firebase server time) are shifted to fixed
  /// UTC+8 (Philippine Standard Time) so changing the device timezone cannot
  /// alter streak or daily-quiz boundaries.
  static String formatDate(DateTime dt) {
    final canonical = dt.isUtc ? dt.add(const Duration(hours: 8)) : dt;
    final y = canonical.year.toString().padLeft(4, '0');
    final m = canonical.month.toString().padLeft(2, '0');
    final d = canonical.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseDateOnly(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    // Use UTC date-only to avoid daylight saving time off-by-one differences.
    return DateTime.utc(y, m, d);
  }

  static DateTime _localDateOnly(DateTime dt) {
    final canonical = dt.isUtc ? dt.add(const Duration(hours: 8)) : dt;
    return DateTime.utc(canonical.year, canonical.month, canonical.day);
  }

  /// Number of active consecutive days as of [now] (0 if missed a day).
  int effectiveConsecutiveDays([DateTime? now]) {
    final last = _parseDateOnly(lastActiveDate);
    if (last == null || consecutiveDays <= 0) return 0;
    final today = _localDateOnly(now ?? DateTime.now());
    final diff = today.difference(last).inDays;
    if (diff == 0 || diff == 1) return consecutiveDays;
    return 0;
  }

  /// Active TikTok-style streak count (0 while locked, 1 on day 3, 2 on day 4...).
  int streakCountAt([DateTime? now]) {
    final days = effectiveConsecutiveDays(now);
    if (days < daysToUnlock) return 0;
    return days - (daysToUnlock - 1);
  }

  bool isUnlockedAt([DateTime? now]) => streakCountAt(now) > 0;

  bool isCompletedToday([DateTime? now]) =>
      lastActiveDate == formatDate(now ?? DateTime.now());

  /// Progress toward unlocking Day 1 (`0`..`3`).
  int unlockProgressAt([DateTime? now]) =>
      effectiveConsecutiveDays(now).clamp(0, daysToUnlock);

  /// Records a completed quiz at [now] and returns the updated [StreakModel].
  /// Multiple completions on the same local calendar day are idempotent.
  StreakModel recordQuizCompletion([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final todayStr = formatDate(ref);
    if (lastActiveDate == todayStr && consecutiveDays > 0) {
      return this;
    }

    final last = _parseDateOnly(lastActiveDate);
    final today = _localDateOnly(ref);
    final diff = last == null ? -1 : today.difference(last).inDays;

    final nextConsecutive = (diff == 1 && consecutiveDays > 0)
        ? consecutiveDays + 1
        : 1;
    final nextStreak = nextConsecutive >= daysToUnlock
        ? nextConsecutive - (daysToUnlock - 1)
        : 0;
    final nextLongest =
        nextStreak > longestStreak ? nextStreak : longestStreak;

    return StreakModel(
      consecutiveDays: nextConsecutive,
      lastActiveDate: todayStr,
      longestStreak: nextLongest,
    );
  }

  factory StreakModel.fromMap(Map<String, dynamic> map) {
    final serverEpoch = map['serverUpdatedAt'];
    String? serverDate;
    if (serverEpoch is num && serverEpoch > 0) {
      final serverUtc =
          DateTime.fromMillisecondsSinceEpoch(serverEpoch.toInt(), isUtc: true);
      serverDate = formatDate(serverUtc);
    }
    final rawLast = asString(map['lastActiveDate']);
    final effectiveLast = serverDate ?? (rawLast.isEmpty ? null : rawLast);
    return StreakModel(
      consecutiveDays: asInt(map['consecutiveDays']),
      lastActiveDate: effectiveLast,
      longestStreak: asInt(map['longestStreak']),
    );
  }

  Map<String, dynamic> toMap() => {
        'consecutiveDays': consecutiveDays,
        if (lastActiveDate != null) 'lastActiveDate': lastActiveDate,
        'longestStreak': longestStreak,
      };

  String toJson() => jsonEncode(toMap());

  factory StreakModel.fromJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return StreakModel.fromMap(decoded);
    }
    return const StreakModel();
  }
}
