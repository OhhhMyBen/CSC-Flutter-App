import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/streak_model.dart';
import 'firebase_database_service.dart';
import 'local_storage_service.dart';
import 'offline_sync_service.dart';
import 'server_time_service.dart';

/// Persists and loads the user's daily quiz streak across local storage and
/// Firebase Realtime Database (`/userProgress/{uid}/streak`).
class StreakService {
  StreakService._();

  static final StreakService instance = StreakService._();

  static const String _localPrefix = 'user_streak_';

  String _localKey(String uid) => '$_localPrefix$uid';

  String _firebasePath(String uid) => '${FirebasePaths.progressOf(uid)}/streak';

  StreakModel loadLocal(String uid) {
    try {
      final raw = LocalStorageService.instance.getString(_localKey(uid));
      if (raw == null || raw.isEmpty) return const StreakModel();
      return StreakModel.fromJson(raw);
    } catch (_) {
      return const StreakModel();
    }
  }

  Future<void> saveLocal(String uid, StreakModel streak) async {
    try {
      await LocalStorageService.instance
          .setString(_localKey(uid), streak.toJson());
    } catch (_) {
      // Non-blocking fallback if local storage isn't initialized in a test.
    }
  }

  /// Loads the streak from Firebase when available and falls back to local cache.
  Future<StreakModel> loadStreak(
    String uid, {
    FirebaseDatabaseService? db,
  }) async {
    await ServerTimeService.instance.getTrustedNow(db: db);
    final local = loadLocal(uid);
    if (db == null || uid.isEmpty || uid == 'anonymous') {
      return local;
    }
    try {
      final map = await db.getMap(_firebasePath(uid));
      if (map != null) {
        final remote = StreakModel.fromMap(toStringMap(map));
        await saveLocal(uid, remote);
        return remote;
      }
    } catch (_) {
      // Fall back to local cache.
    }
    return local;
  }

  /// Records a completed quiz for today using Firebase server time, stamps
  /// `ServerValue.timestamp` on Firebase, and returns the updated [StreakModel].
  Future<StreakModel> recordQuizCompletion(
    String uid, {
    FirebaseDatabaseService? db,
    DateTime? now,
  }) async {
    final trustedNow = now ?? await ServerTimeService.instance.getTrustedNow(db: db);
    final current = await loadStreak(uid, db: db);
    final updated = current.recordQuizCompletion(trustedNow);
    if (identical(updated, current)) {
      return current;
    }

    await saveLocal(uid, updated);
    if (db != null && uid.isNotEmpty && uid != 'anonymous') {
      try {
        await db.set(_firebasePath(uid), {
          ...updated.toMap(),
          'serverUpdatedAt': db.serverTimestamp,
        });
      } catch (_) {
        // Queue for automatic sync once connectivity returns.
        await OfflineSyncService.instance.markStreakDirty(uid);
      }
    }
    return updated;
  }
}
