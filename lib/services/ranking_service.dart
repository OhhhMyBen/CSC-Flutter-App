import 'dart:convert';

import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/leaderboard_model.dart';
import 'firebase_database_service.dart';
import 'local_storage_service.dart';

/// Manages monthly Ranked Challenge attempts and leaderboard entries.
class RankingService {
  RankingService._();

  static final RankingService instance = RankingService._();

  static const String _attemptPrefix = 'ranked_attempt_';
  static const String _questionCountLocalKey = 'monthly_ranking_question_count';
  static const String _questionCountRemoteKey = 'monthlyRankingQuestionCount';

  String _localKey(String monthKey, String uid) =>
      '$_attemptPrefix${monthKey}_$uid';

  int _readLocalQuestionCount() {
    try {
      final raw = LocalStorageService.instance.getString(_questionCountLocalKey);
      final parsed = raw == null ? null : int.tryParse(raw);
      if (parsed != null && parsed > 0) return parsed;
    } catch (_) {}
    return LeaderboardModel.questionLimit;
  }

  Future<int> getMonthlyQuestionCount({FirebaseDatabaseService? db}) async {
    final fallback = _readLocalQuestionCount();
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

  /// Fetches and sorts all leaderboard entries for [monthKey].
  Future<List<LeaderboardModel>> fetchMonthlyRankings(
    String monthKey, {
    FirebaseDatabaseService? db,
  }) async {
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
    entries.sort(LeaderboardModel.compareEntries);
    return entries;
  }

  /// Checks whether [uid] has already completed the [monthKey] Ranked Challenge.
  Future<LeaderboardModel?> getUserAttempt(
    String monthKey,
    String uid, {
    FirebaseDatabaseService? db,
  }) async {
    final local = loadLocalAttempt(monthKey, uid);
    if (local != null) return local;
    if (db == null || uid.isEmpty || uid == 'anonymous') return null;

    try {
      final map = await db.getMap(
        FirebasePaths.monthlyLeaderboardEntry(monthKey, uid),
      );
      if (map != null) {
        final entry = LeaderboardModel.fromMap(toStringMap(map), uid: uid);
        await saveLocalAttempt(entry);
        return entry;
      }
    } catch (_) {}
    return null;
  }

  /// Persists a user's monthly ranked challenge score locally and to Firebase.
  Future<void> submitEntry(
    LeaderboardModel entry, {
    FirebaseDatabaseService? db,
  }) async {
    await saveLocalAttempt(entry);
    if (db != null && entry.uid.isNotEmpty && entry.uid != 'anonymous') {
      final monthKey = entry.monthKey.isEmpty
          ? LeaderboardModel.currentMonthKey()
          : entry.monthKey;
      try {
        await db.set(
          FirebasePaths.monthlyLeaderboardEntry(monthKey, entry.uid),
          entry.toMap(),
        );
      } catch (_) {}
    }
  }
}
