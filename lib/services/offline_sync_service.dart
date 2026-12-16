import 'dart:convert';

import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/exam_result_model.dart';
import 'firebase_database_service.dart';
import 'local_storage_service.dart';
import 'streak_service.dart';

/// Queues quiz results and streak updates made offline and syncs them to
/// Firebase Realtime Database when connectivity returns.
class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  static const String _pendingResultsKey = 'pending_exam_results_v1';
  static const String _pendingStreaksKey = 'pending_streak_sync_v1';

  List<Map<String, dynamic>> _loadPendingResults() {
    try {
      final raw = LocalStorageService.instance.getString(_pendingResultsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((m) => toStringMap(m))
          .where((m) => asString(m['id']).isNotEmpty && m['data'] is Map)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _savePendingResults(List<Map<String, dynamic>> items) async {
    try {
      await LocalStorageService.instance
          .setString(_pendingResultsKey, jsonEncode(items));
    } catch (_) {}
  }

  Set<String> _loadPendingStreakUids() {
    try {
      final raw = LocalStorageService.instance.getString(_pendingStreaksKey);
      if (raw == null || raw.isEmpty) return <String>{};
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return decoded.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _savePendingStreakUids(Set<String> uids) async {
    try {
      await LocalStorageService.instance
          .setString(_pendingStreaksKey, jsonEncode(uids.toList()));
    } catch (_) {}
  }

  Future<void> enqueueExamResult(ExamResultModel result) async {
    final queue = _loadPendingResults();
    queue.removeWhere((item) => item['id'] == result.id);
    queue.add({
      'id': result.id,
      'data': result.toMap(),
    });
    await _savePendingResults(queue);
  }

  Future<void> markStreakDirty(String uid) async {
    if (uid.isEmpty || uid == 'anonymous') return;
    final uids = _loadPendingStreakUids()..add(uid);
    await _savePendingStreakUids(uids);
  }

  int pendingCount() =>
      _loadPendingResults().length + _loadPendingStreakUids().length;

  /// Uploads any queued exam results and dirty streaks to Firebase.
  /// Returns the number of items successfully synced.
  Future<int> syncPending({required FirebaseDatabaseService db}) async {
    int synced = 0;

    // 1. Sync pending exam results
    final results = _loadPendingResults();
    if (results.isNotEmpty) {
      final remaining = <Map<String, dynamic>>[];
      for (final item in results) {
        final id = asString(item['id']);
        final data = toStringMap(item['data']);
        try {
          await db.set(FirebasePaths.examResult(id), data);
          synced++;
        } catch (_) {
          remaining.add(item);
        }
      }
      await _savePendingResults(remaining);
    }

    // 2. Sync pending streaks
    final dirtyUids = _loadPendingStreakUids();
    if (dirtyUids.isNotEmpty) {
      final remainingUids = <String>{};
      for (final uid in dirtyUids) {
        try {
          final localStreak = StreakService.instance.loadLocal(uid);
          await db.set('${FirebasePaths.progressOf(uid)}/streak', {
            ...localStreak.toMap(),
            'serverUpdatedAt': db.serverTimestamp,
          });
          synced++;
        } catch (_) {
          remainingUids.add(uid);
        }
      }
      await _savePendingStreakUids(remainingUids);
    }

    return synced;
  }
}
