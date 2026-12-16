import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/helpers/app_logger.dart';
import '../core/helpers/map_parsing.dart';
import '../models/exam_session_model.dart';
import '../models/question_model.dart';

/// Thin wrapper over SharedPreferences for lightweight local state:
/// theme, settings and the in-progress exam session.
///
/// Firebase remains the source of truth for all real data.
class LocalStorageService {
  LocalStorageService._();

  static final LocalStorageService instance = LocalStorageService._();

  static const String themeModeKey = 'theme_mode';
  static const String _examSessionPrefix = 'exam_session_';
  static const String _bookmarkedQuestionsKey = 'bookmarked_questions';
  static const String _cachedQuestionsKey = 'cached_questions_v1';
  static const String _cachedQuestionsUpdatedAtKey =
      'cached_questions_updated_at';

  SharedPreferences? _prefs;

  /// Must be awaited once during app start-up.
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Test hook to inject a mock-backed instance.
  @visibleForTesting
  void initWith(SharedPreferences prefs) => _prefs = prefs;

  SharedPreferences get _store {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('LocalStorageService.init() must complete before use.');
    }
    return prefs;
  }

  String? getString(String key) => _store.getString(key);

  Future<void> setString(String key, String value) =>
      _store.setString(key, value);

  bool? getBool(String key) => _store.getBool(key);

  Future<void> setBool(String key, bool value) => _store.setBool(key, value);

  Future<void> remove(String key) => _store.remove(key);

  // ---- Exam session (one resumable session per user) ----

  String _sessionKey(String uid) => '$_examSessionPrefix$uid';

  Future<void> saveExamSession(ExamSessionModel session) =>
      setString(_sessionKey(session.userId), session.toJson());

  /// Returns the saved session, or null when none exists or the stored data is
  /// corrupt (corrupt data is discarded rather than crashing the app).
  Future<ExamSessionModel?> loadExamSession(String uid) async {
    final raw = getString(_sessionKey(uid));
    if (raw == null) return null;
    try {
      final session = ExamSessionModel.fromJson(raw);
      if (session.completed || session.questionIds.isEmpty) {
        await remove(_sessionKey(uid));
        return null;
      }
      return session;
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Discarding corrupt exam session',
          error: e, stackTrace: st);
      await remove(_sessionKey(uid));
      return null;
    }
  }

  Future<void> clearExamSession(String uid) => remove(_sessionKey(uid));

  // ---- Bookmarked questions ----

  Set<String> getBookmarkedQuestionIds() {
    final list = _store.getStringList(_bookmarkedQuestionsKey);
    return list == null ? <String>{} : list.toSet();
  }

  Future<void> setBookmarkedQuestionIds(Set<String> ids) async {
    await _store.setStringList(_bookmarkedQuestionsKey, ids.toList());
  }

  Future<Set<String>> toggleBookmarkedQuestion(String questionId) async {
    final current = getBookmarkedQuestionIds();
    if (current.contains(questionId)) {
      current.remove(questionId);
    } else {
      current.add(questionId);
    }
    await _store.setStringList(_bookmarkedQuestionsKey, current.toList());
    return current;
  }

  // ---- Offline question cache ----

  Future<void> saveCachedQuestions(
    Map<String, List<QuestionModel>> byCategory,
  ) async {
    try {
      final encoded = <String, List<Map<String, dynamic>>>{};
      byCategory.forEach((category, list) {
        encoded[category] = list.map((q) => q.toMap()).toList();
      });
      await _store.setString(_cachedQuestionsKey, jsonEncode(encoded));
      await _store.setString(
        _cachedQuestionsUpdatedAtKey,
        DateTime.now().toUtc().toIso8601String(),
      );
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Failed to cache questions',
          error: e, stackTrace: st);
    }
  }

  Map<String, List<QuestionModel>> loadCachedQuestions({
    bool activeOnly = false,
  }) {
    try {
      final raw = _store.getString(_cachedQuestionsKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};

      final result = <String, List<QuestionModel>>{};
      decoded.forEach((catKey, value) {
        final category = catKey.toString();
        if (value is! List) return;
        final list = <QuestionModel>[];
        for (final item in value) {
          if (item is Map) {
            final map = toStringMap(item);
            if (asString(map['category']).isEmpty) {
              map['category'] = category;
            }
            final q = QuestionModel.fromMap(
              map,
              id: asString(map['id']),
            );
            if (!activeOnly || q.isActive) {
              list.add(q);
            }
          }
        }
        if (list.isNotEmpty) {
          result[category] = list;
        }
      });
      return result;
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Discarding corrupt question cache',
          error: e, stackTrace: st);
      return {};
    }
  }

  DateTime? getCachedQuestionsUpdatedAt() {
    try {
      final raw = _store.getString(_cachedQuestionsUpdatedAtKey);
      return raw == null || raw.isEmpty ? null : DateTime.tryParse(raw);
    } catch (_) {
      return null;
    }
  }
}
