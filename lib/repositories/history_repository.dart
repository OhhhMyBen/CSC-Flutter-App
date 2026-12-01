import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/exam_session_history_model.dart';
import '../services/firebase_database_service.dart';

abstract class HistoryRepository {
  Future<List<ExamSessionHistoryModel>> fetchHistoryForUser(String userIdentifier);
  Future<void> saveHistorySession({
    required String parentKey,
    required ExamSessionHistoryModel session,
  });
}

class FirebaseHistoryRepository implements HistoryRepository {
  FirebaseHistoryRepository(this._db);

  final FirebaseDatabaseService _db;

  @override
  Future<List<ExamSessionHistoryModel>> fetchHistoryForUser(
    String userIdentifier,
  ) async {
    final rootHistory = await _db.getMap(FirebasePaths.history);
    if (rootHistory == null) return const [];

    final results = <ExamSessionHistoryModel>[];
    for (final parentEntry in rootHistory.entries) {
      final parentData = toStringMap(parentEntry.value);
      for (final sessionEntry in parentData.entries) {
        final sessionData = toStringMap(sessionEntry.value);
        if (sessionData.isEmpty) continue;
        final history = ExamSessionHistoryModel.fromMap(
          sessionData,
          sessionId: sessionEntry.key,
        );
        if (history.userIdentifier.toLowerCase() == userIdentifier.toLowerCase()) {
          results.add(history);
        }
      }
    }

    results.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return results;
  }

  @override
  Future<void> saveHistorySession({
    required String parentKey,
    required ExamSessionHistoryModel session,
  }) async {
    final path = FirebasePaths.historySession(parentKey, session.sessionId);
    await _db.set(path, session.toMap());
  }
}
