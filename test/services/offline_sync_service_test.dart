import 'package:csc_app/models/exam_result_model.dart';
import 'package:csc_app/models/exam_session_model.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/streak_model.dart';
import 'package:csc_app/services/firebase_database_service.dart';
import 'package:csc_app/services/local_storage_service.dart';
import 'package:csc_app/services/offline_sync_service.dart';
import 'package:csc_app/services/streak_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDb implements FirebaseDatabaseService {
  final Map<String, Object?> writes = {};
  bool shouldFail = false;

  @override
  Object get serverTimestamp => 1765778400000;

  @override
  Future<DateTime> getServerNow() async =>
      DateTime.fromMillisecondsSinceEpoch(1765778400000, isUtc: true);

  @override
  Future<void> set(String path, Object? value) async {
    if (shouldFail) throw Exception('Offline');
    writes[path] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    LocalStorageService.instance.initWith(prefs);
  });

  test('caches and restores questions locally with activeOnly filter', () async {
    final qActive = QuestionModel.fromMap({
      'id': 'Q1',
      'category': 'General Information',
      'question': 'Active Q?',
      'choices': {'A': 'Yes', 'B': 'No'},
      'correctAnswer': 'A',
      'status': 'active',
    });
    final qDraft = QuestionModel.fromMap({
      'id': 'Q2',
      'category': 'General Information',
      'question': 'Inactive Q?',
      'choices': {'A': 'Yes', 'B': 'No'},
      'correctAnswer': 'A',
      'status': 'inactive',
    });

    await LocalStorageService.instance.saveCachedQuestions({
      'General Information': [qActive, qDraft],
    });

    final all = LocalStorageService.instance.loadCachedQuestions();
    expect(all['General Information']?.length, 2);

    final active =
        LocalStorageService.instance.loadCachedQuestions(activeOnly: true);
    expect(active['General Information']?.length, 1);
    expect(active['General Information']?.first.id, 'Q1');
    expect(LocalStorageService.instance.getCachedQuestionsUpdatedAt(), isNotNull);
  });

  test('queues offline exam results and dirty streaks and syncs when online',
      () async {
    final result = ExamResultModel(
      id: 'res_1',
      userId: 'u1',
      mode: ExamMode.practice,
      category: 'General Information',
      totalQuestions: 5,
      correctAnswers: 4,
      wrongAnswers: 1,
      unanswered: 0,
      accuracy: 80,
      startedAt: DateTime.utc(2026, 12, 16, 1, 0),
      completedAt: DateTime.utc(2026, 12, 16, 1, 5),
      timeUsedSeconds: 300,
      answers: const {},
    );

    await StreakService.instance.saveLocal(
      'u1',
      const StreakModel(
        consecutiveDays: 3,
        lastActiveDate: '2026-12-16',
        longestStreak: 1,
      ),
    );
    await OfflineSyncService.instance.enqueueExamResult(result);
    await OfflineSyncService.instance.markStreakDirty('u1');
    expect(OfflineSyncService.instance.pendingCount(), 2);

    final fakeDb = _FakeDb()..shouldFail = true;
    final failedCount =
        await OfflineSyncService.instance.syncPending(db: fakeDb);
    expect(failedCount, 0);
    expect(OfflineSyncService.instance.pendingCount(), 2);

    fakeDb.shouldFail = false;
    final syncedCount =
        await OfflineSyncService.instance.syncPending(db: fakeDb);
    expect(syncedCount, 2);
    expect(OfflineSyncService.instance.pendingCount(), 0);
    expect(fakeDb.writes.containsKey('examResults/res_1'), isTrue);
    expect(fakeDb.writes.containsKey('userProgress/u1/streak'), isTrue);
  });
}
