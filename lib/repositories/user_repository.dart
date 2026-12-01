import 'package:firebase_auth/firebase_auth.dart';

import '../app/constants/app_constants.dart';
import '../app/constants/firebase_paths.dart';
import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/app_logger.dart';
import '../core/helpers/map_parsing.dart';
import '../models/exam_session_history_model.dart';
import '../models/question_model.dart';
import '../models/review_schedule_model.dart';
import '../models/user_model.dart';
import '../models/weak_topic_model.dart';
import '../services/firebase_database_service.dart';

/// User profile access.
abstract class UserRepository {
  Future<UserModel?> getUser(String uid);

  /// Emits the profile whenever it changes (used to react to status changes).
  Stream<UserModel?> watchUser(String uid);

  Future<void> touchLastLogin(String uid);

  /// Updates only the fields a user is allowed to edit themselves.
  /// Role, status and registration code are never writable here.
  Future<void> updateProfile(
    String uid, {
    required String firstName,
    required String middleName,
    required String lastName,
    required String profession,
    required String address,
  });

  Future<String> resolveUserKey(String uid, {String? email, String? username});

  Future<void> recordPracticeResult({
    required String userKey,
    required int correctCount,
    required int wrongCount,
    required List<String> completedQuestionIds,
    required List<Map<String, dynamic>> weakQuestions,
    required ExamSessionHistoryModel historySession,
  });

  /// Updates `/weakTopics/{uid}` and `/reviewSchedules/{uid}` for answered
  /// questions so wrong answers are queued for spaced-repetition retest and
  /// correct answers advance mastery.
  Future<void> recordWeakTopicOutcomes({
    required String uid,
    required List<QuestionModel> questions,
    required Map<String, String> userAnswers,
  });
}

class FirebaseUserRepository implements UserRepository {
  FirebaseUserRepository(this._db);

  final FirebaseDatabaseService _db;

  @override
  Future<UserModel?> getUser(String uid) async {
    final map = await _db.getMap(FirebasePaths.user(uid));
    if (map != null) return UserModel.fromMap(map, id: uid);

    // Profile auto-repair fallback: search DB by email or username or activation key
    final repairedProfile = await _repairMissingProfile(uid);
    return repairedProfile;
  }

  Future<UserModel?> _repairMissingProfile(String uid) async {
    try {
      final authUser = FirebaseAuth.instance.currentUser;
      final email = authUser?.email ?? '';
      final emailPrefix = email.contains('@') ? email.split('@').first : '';

      String username = emailPrefix.isNotEmpty ? emailPrefix : 'user_$uid';
      Map<String, dynamic>? existingProfileMap;

      // 1. Search /users node for matching email or username
      final usersMap = await _db.getMap('users');
      if (usersMap != null) {
        for (final entry in usersMap.entries) {
          final val = toStringMap(entry.value);
          final uEmail = asString(val['email']).toLowerCase();
          final uName = asString(val['username']).toLowerCase();
          if ((email.isNotEmpty && uEmail == email.toLowerCase()) ||
              (emailPrefix.isNotEmpty && uName == emailPrefix.toLowerCase()) ||
              entry.key.toLowerCase() == emailPrefix.toLowerCase()) {
            existingProfileMap = val;
            if (asString(val['username']).isNotEmpty) {
              username = asString(val['username']);
            }
            break;
          }
        }
      }

      // 2. Search /activation_keys node for usedBy
      if (existingProfileMap == null) {
        final keysMap = await _db.getMap('activation_keys');
        if (keysMap != null) {
          for (final entry in keysMap.entries) {
            final val = toStringMap(entry.value);
            final usedBy = asString(val['usedBy']);
            if (usedBy.isNotEmpty &&
                (usedBy.toLowerCase() == username.toLowerCase() ||
                    usedBy.toLowerCase() == emailPrefix.toLowerCase())) {
              username = usedBy;
              break;
            }
          }
        }
      }

      final now = nowUtc();
      final profile = existingProfileMap != null
          ? UserModel.fromMap(existingProfileMap, id: uid)
          : UserModel(
              id: uid,
              firstName: username,
              middleName: '',
              lastName: '',
              email: email,
              username: username,
              birthDate: '2000-01-01',
              profession: 'Student',
              address: 'Philippines',
              role: username.toLowerCase() == 'admin' ? UserRole.admin : UserRole.student,
              status: AccountStatus.active,
              registrationCode: 'LEGACY-USER',
              createdAt: now,
              updatedAt: now,
            );

      final profileMap = profile.toMap();
      profileMap['id'] = uid;

      await _db.update({
        FirebasePaths.user(uid): profileMap,
        FirebasePaths.username(username): {'uid': uid, 'email': email},
        if (email.isNotEmpty) FirebasePaths.email(email): {'uid': uid},
      });

      return profile;
    } catch (e) {
      AppLogger.warn('UserRepository', 'Failed to auto-repair missing user profile ($e)');
      return null;
    }
  }

  @override
  Stream<UserModel?> watchUser(String uid) {
    return _db.watch(FirebasePaths.user(uid)).map((value) {
      final map = toStringMap(value);
      return map.isEmpty ? null : UserModel.fromMap(map, id: uid);
    });
  }

  @override
  Future<void> touchLastLogin(String uid) {
    return _db.update({
      '${FirebasePaths.user(uid)}/lastLoginAt': nowUtc().toIsoUtc(),
    });
  }

  @override
  Future<void> updateProfile(
    String uid, {
    required String firstName,
    required String middleName,
    required String lastName,
    required String profession,
    required String address,
  }) {
    final base = FirebasePaths.user(uid);
    return _db.update({
      '$base/firstName': firstName.trim(),
      '$base/middleName': middleName.trim(),
      '$base/lastName': lastName.trim(),
      '$base/profession': profession.trim(),
      '$base/address': address.trim(),
      '$base/updatedAt': nowUtc().toIsoUtc(),
    });
  }

  @override
  Future<String> resolveUserKey(String uid, {String? email, String? username}) async {
    try {
      final direct = await _db.getMap(FirebasePaths.user(uid));
      if (direct != null) return uid;

      final cleanEmail = email?.trim().toLowerCase() ?? '';
      final cleanUsername = username?.trim().toLowerCase() ?? '';

      final usersMap = await _db.getMap('users');
      if (usersMap != null) {
        for (final entry in usersMap.entries) {
          final val = toStringMap(entry.value);
          final uEmail = asString(val['email']).toLowerCase();
          final uName = asString(val['username']).toLowerCase();
          if ((cleanEmail.isNotEmpty && uEmail == cleanEmail) ||
              (cleanUsername.isNotEmpty && uName == cleanUsername) ||
              (cleanEmail.isNotEmpty && entry.key.toLowerCase() == cleanEmail) ||
              (cleanUsername.isNotEmpty && entry.key.toLowerCase() == cleanUsername)) {
            return entry.key;
          }
        }
      }
    } catch (e) {
      AppLogger.warn('UserRepository', 'Error resolving user key ($e)');
    }
    return uid;
  }

  @override
  Future<void> recordPracticeResult({
    required String userKey,
    required int correctCount,
    required int wrongCount,
    required List<String> completedQuestionIds,
    required List<Map<String, dynamic>> weakQuestions,
    required ExamSessionHistoryModel historySession,
  }) async {
    try {
      final userMap = await _db.getMap(FirebasePaths.user(userKey)) ?? {};
      final currentCorrect = asInt(userMap['totalCorrect'], 0);
      final currentWrong = asInt(userMap['totalWrong'], 0);

      final updates = <String, dynamic>{
        '${FirebasePaths.user(userKey)}/totalCorrect': currentCorrect + correctCount,
        '${FirebasePaths.user(userKey)}/totalWrong': currentWrong + wrongCount,
        FirebasePaths.historySession(userKey, historySession.sessionId):
            historySession.toMap(),
      };

      for (final qId in completedQuestionIds) {
        updates['${FirebasePaths.user(userKey)}/completed_questions/$qId'] = true;
      }

      for (final wq in weakQuestions) {
        final qId = asString(wq['id']);
        if (qId.isNotEmpty) {
          updates['${FirebasePaths.user(userKey)}/weak_questions/$qId'] = wq;
        }
      }

      await _db.update(updates);
    } catch (e, st) {
      AppLogger.error('UserRepository', 'Failed to record practice result ($e)',
          error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> recordWeakTopicOutcomes({
    required String uid,
    required List<QuestionModel> questions,
    required Map<String, String> userAnswers,
  }) async {
    if (uid.isEmpty || uid == 'anonymous' || questions.isEmpty) return;

    try {
      final existingWeakMap =
          await _db.getMap(FirebasePaths.weakTopicsOf(uid)) ?? {};
      final existingScheduleMap =
          await _db.getMap('${FirebasePaths.reviewSchedules}/$uid') ?? {};

      final updates = <String, dynamic>{};
      final now = nowUtc();

      for (final q in questions) {
        final selected = userAnswers[q.id];
        if (selected == null || selected.trim().isEmpty) continue;

        final isCorrect = q.isCorrect(selected.trim());
        final rawWeak = toStringMap(existingWeakMap[q.id]);
        final rawSchedule = toStringMap(existingScheduleMap[q.id]);

        if (!isCorrect) {
          final currentWeak = rawWeak.isNotEmpty
              ? WeakTopicModel.fromMap(rawWeak, id: q.id)
              : WeakTopicModel(
                  questionId: q.id,
                  category: q.category,
                  subcategory: q.subcategory,
                  wrongCount: 0,
                  correctCount: 0,
                  consecutiveCorrect: 0,
                  mastered: false,
                );
          updates[FirebasePaths.weakTopic(uid, q.id)] =
              currentWeak.recordWrong().toMap();

          final currentSchedule = rawSchedule.isNotEmpty
              ? ReviewScheduleModel.fromMap(rawSchedule, id: q.id)
              : ReviewScheduleModel(
                  questionId: q.id,
                  userId: uid,
                  intervalDays: 0,
                  easeFactor: 2.5,
                  repetitions: 0,
                  nextReviewAt: now,
                );
          updates['${FirebasePaths.reviewSchedules}/$uid/${q.id}'] =
              currentSchedule.afterReview(correct: false, now: now).toMap();
        } else {
          if (rawWeak.isNotEmpty) {
            final currentWeak = WeakTopicModel.fromMap(rawWeak, id: q.id);
            updates[FirebasePaths.weakTopic(uid, q.id)] = currentWeak
                .recordCorrect(threshold: AppConstants.masteryThreshold)
                .toMap();
          }
          if (rawSchedule.isNotEmpty) {
            final currentSchedule =
                ReviewScheduleModel.fromMap(rawSchedule, id: q.id);
            updates['${FirebasePaths.reviewSchedules}/$uid/${q.id}'] =
                currentSchedule.afterReview(correct: true, now: now).toMap();
          }
        }
      }

      if (updates.isNotEmpty) {
        await _db.update(updates);
      }
    } catch (e, st) {
      AppLogger.error(
        'UserRepository',
        'Failed to record weak topic outcomes ($e)',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }
}
