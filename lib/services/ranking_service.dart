import 'dart:convert';

import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/leaderboard_model.dart';
import 'firebase_database_service.dart';
import 'local_storage_service.dart';
import 'server_time_service.dart';

/// Manages Daily Quiz scores, missed-day penalties, monthly leaderboards,
/// and admin-configurable ranking settings.
class RankingService {
  RankingService._();

  static final RankingService instance = RankingService._();

  static const String _attemptPrefix = 'ranked_attempt_';
  static const String _questionCountLocalKey = 'monthly_ranking_question_count';
  static const String _questionCountRemoteKey = 'monthlyRankingQuestionCount';
  static const String _missedPenaltyLocalKey = 'daily_quiz_missed_penalty';
  static const String _missedPenaltyRemoteKey = 'dailyQuizMissedPenalty';

  String _localKey(String monthKey, String uid) =>
      '$_attemptPrefix${monthKey}_$uid';

  int _readLocalInt(String key, int fallback, {int minValue = 1}) {
    try {
      final raw = LocalStorageService.instance.getString(key);
      final parsed = raw == null ? null : int.tryParse(raw);
      if (parsed != null && parsed >= minValue) return parsed;
    } catch (_) {}
    return fallback;
  }

  Future<int> getMonthlyQuestionCount({FirebaseDatabaseService? db}) async {
    final fallback = _readLocalInt(
      _questionCountLocalKey,
      LeaderboardModel.questionLimit,
      minValue: 1,
    );
    if (db == null) return fallback;
    try {
      final map = await db.getMap(FirebasePaths.appSettings);
      final remote = asInt(map?[_questionCountRemoteKey]);
      if (remote > 0) {
        await LocalStorageService.instance
            .setString(_questionCountLocalKey, remote.toString());
        return remote;
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> setMonthlyQuestionCount(
    int count, {
    FirebaseDatabaseService? db,
  }) async {
    final safeCount = count < 1 ? 1 : count;
    try {
      await LocalStorageService.instance
          .setString(_questionCountLocalKey, safeCount.toString());
    } catch (_) {}
    if (db != null) {
      await db.update({
        '${FirebasePaths.appSettings}/$_questionCountRemoteKey': safeCount,
      });
    }
  }

  Future<int> getMissedDayPenalty({FirebaseDatabaseService? db}) async {
    final fallback = _readLocalInt(
      _missedPenaltyLocalKey,
      LeaderboardModel.defaultMissedDayPenalty,
      minValue: 0,
    );
    if (db == null) return fallback;
    try {
      final map = await db.getMap(FirebasePaths.appSettings);
      if (map != null && map.containsKey(_missedPenaltyRemoteKey)) {
        final remote = asInt(map[_missedPenaltyRemoteKey]);
        final safe = remote < 0 ? 0 : remote;
        await LocalStorageService.instance
            .setString(_missedPenaltyLocalKey, safe.toString());
        return safe;
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> setMissedDayPenalty(
    int penalty, {
    FirebaseDatabaseService? db,
  }) async {
    final safePenalty = penalty < 0 ? 0 : penalty;
    try {
      await LocalStorageService.instance
          .setString(_missedPenaltyLocalKey, safePenalty.toString());
    } catch (_) {}
    if (db != null) {
      await db.update({
        '${FirebasePaths.appSettings}/$_missedPenaltyRemoteKey': safePenalty,
      });
    }
  }

  /// Saves both ranking settings atomically to `/appSettings`.
  Future<void> saveRankingSettings({
    required int questionCount,
    required int missedDayPenalty,
    FirebaseDatabaseService? db,
  }) async {
    final safeCount = questionCount < 1 ? 1 : questionCount;
    final safePenalty = missedDayPenalty < 0 ? 0 : missedDayPenalty;
    try {
      await LocalStorageService.instance
          .setString(_questionCountLocalKey, safeCount.toString());
      await LocalStorageService.instance
          .setString(_missedPenaltyLocalKey, safePenalty.toString());
    } catch (_) {}
    if (db != null) {
      await db.update({
        '${FirebasePaths.appSettings}/$_questionCountRemoteKey': safeCount,
        '${FirebasePaths.appSettings}/$_missedPenaltyRemoteKey': safePenalty,
      });
    }
  }

  /// Force-resets the leaderboard for [monthKey] (admin testing utility).
  Future<void> forceResetMonthlyRankings(
    String monthKey, {
    String? currentUid,
    FirebaseDatabaseService? db,
  }) async {
    if (db != null) {
      await db.remove(FirebasePaths.monthlyLeaderboard(monthKey));
    }
    if (currentUid != null && currentUid.isNotEmpty) {
      await clearLocalAttempt(monthKey, currentUid);
    }
  }

  Future<void> clearLocalAttempt(String monthKey, String uid) async {
    try {
      await LocalStorageService.instance.remove(_localKey(monthKey, uid));
    } catch (_) {}
  }

  LeaderboardModel? loadLocalAttempt(String monthKey, String uid) {
    try {
      final raw =
          LocalStorageService.instance.getString(_localKey(monthKey, uid));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return LeaderboardModel.fromMap(decoded, uid: uid);
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveLocalAttempt(LeaderboardModel entry) async {
    try {
      final monthKey = entry.monthKey.isEmpty
          ? LeaderboardModel.currentMonthKey()
          : entry.monthKey;
      await LocalStorageService.instance.setString(
        _localKey(monthKey, entry.uid),
        jsonEncode(entry.toMap()),
      );
    } catch (_) {}
  }

  /// Fetches and sorts all leaderboard entries for [monthKey] using live
  /// missed-day penalties.
  Future<List<LeaderboardModel>> fetchMonthlyRankings(
    String monthKey, {
    int? missedDayPenalty,
    FirebaseDatabaseService? db,
  }) async {
    final trustedNow = await ServerTimeService.instance.getTrustedNow(db: db);
    final penalty =
        missedDayPenalty ?? await getMissedDayPenalty(db: db);
    final entries = <LeaderboardModel>[];
    if (db != null) {
      try {
        final map = await db.getMap(FirebasePaths.monthlyLeaderboard(monthKey));
        if (map != null) {
          map.forEach((uid, value) {
            final row = toStringMap(value);
            if (row.isNotEmpty) {
              entries.add(LeaderboardModel.fromMap(row, uid: uid));
            }
          });
        }
      } catch (_) {}
    }
    entries.sort(
      (a, b) => LeaderboardModel.compareEffectiveEntries(
        a,
        b,
        missedDayPenalty: penalty,
        now: trustedNow,
      ),
    );
    return entries;
  }

  /// Gets [uid]'s current monthly entry. Prefers Firebase when available so
  /// admin force-resets clear stale local cache automatically.
  Future<LeaderboardModel?> getUserAttempt(
    String monthKey,
    String uid, {
    FirebaseDatabaseService? db,
  }) async {
    if (db != null && uid.isNotEmpty && uid != 'anonymous') {
      try {
        final map = await db.getMap(
          FirebasePaths.monthlyLeaderboardEntry(monthKey, uid),
        );
        if (map != null) {
          final entry = LeaderboardModel.fromMap(toStringMap(map), uid: uid);
          await saveLocalAttempt(entry);
          return entry;
        }
        // Remote entry doesn't exist (e.g. after force reset) -> clear local cache.
        await clearLocalAttempt(monthKey, uid);
        return null;
      } catch (_) {
        // Offline fallback below.
      }
    }
    return loadLocalAttempt(monthKey, uid);
  }

  /// Applies today's Daily Quiz score (deducting any missed-day penalty first)
  /// and persists the updated entry locally and to Firebase.
  Future<({LeaderboardModel entry, int penaltyApplied})> submitDailyQuiz({
    required String uid,
    required String displayName,
    required String monthKey,
    required int todayScore,
    required int todayCorrect,
    required int todayTotal,
    required int todayTimeSeconds,
    FirebaseDatabaseService? db,
    DateTime? now,
  }) async {
    final trustedNow =
        now ?? await ServerTimeService.instance.getTrustedNow(db: db);
    final penalty = await getMissedDayPenalty(db: db);
    final existing = await getUserAttempt(monthKey, uid, db: db) ??
        LeaderboardModel(
          uid: uid,
          displayName: displayName,
          accuracy: 0,
          bestMockScore: 0,
          completedExams: 0,
          updatedAt: trustedNow.toUtc(),
          monthKey: monthKey,
          totalQuestions: 0,
        );

    if (existing.isCompletedToday(trustedNow)) {
      return (entry: existing, penaltyApplied: 0);
    }

    final result = existing.applyDailyQuiz(
      uid: uid,
      displayName: displayName,
      monthKey: monthKey,
      todayScore: todayScore,
      todayCorrect: todayCorrect,
      todayTotal: todayTotal,
      todayTimeSeconds: todayTimeSeconds,
      missedDayPenalty: penalty,
      now: trustedNow,
    );

    await submitEntry(result.entry, db: db);
    return result;
  }

  /// Persists a user's monthly ranked entry locally and to Firebase with an
  /// authoritative `ServerValue.timestamp`.
  Future<void> submitEntry(
    LeaderboardModel entry, {
    FirebaseDatabaseService? db,
  }) async {
    await saveLocalAttempt(entry);
    if (db != null && entry.uid.isNotEmpty && entry.uid != 'anonymous') {
      final monthKey = entry.monthKey.isEmpty
          ? LeaderboardModel.currentMonthKey(ServerTimeService.instance.nowUtc())
          : entry.monthKey;
      try {
        await db.set(
          FirebasePaths.monthlyLeaderboardEntry(monthKey, entry.uid),
          {
            ...entry.toMap(),
            'serverUpdatedAt': db.serverTimestamp,
          },
        );
      } catch (_) {}
    }
  }
}
