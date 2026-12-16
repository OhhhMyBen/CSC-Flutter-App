import '../app/constants/firebase_paths.dart';
import 'firebase_database_service.dart';
import 'local_storage_service.dart';

/// Keeps bookmarked question IDs synced between local storage and Firebase RTDB
/// at `/userProgress/{uid}/bookmarks`.
class BookmarkService {
  BookmarkService._();

  static final BookmarkService instance = BookmarkService._();

  String _bookmarksPath(String uid) =>
      '${FirebasePaths.progressOf(uid)}/bookmarks';

  Set<String> loadLocal() {
    try {
      return LocalStorageService.instance.getBookmarkedQuestionIds();
    } catch (_) {
      return <String>{};
    }
  }

  /// Syncs local bookmarks with Firebase (union merge) so bookmarks survive
  /// reinstalls and switching devices.
  Future<Set<String>> syncBookmarks(
    String uid, {
    FirebaseDatabaseService? db,
  }) async {
    final local = loadLocal();
    if (db == null || uid.isEmpty || uid == 'anonymous') {
      return local;
    }

    try {
      final remoteMap = await db.getMap(_bookmarksPath(uid));
      final remote = <String>{};
      if (remoteMap != null) {
        remoteMap.forEach((key, value) {
          if (value == true || value.toString().toLowerCase() == 'true') {
            remote.add(key);
          }
        });
      }

      final merged = <String>{...local, ...remote};
      if (merged.length != local.length) {
        await LocalStorageService.instance.setBookmarkedQuestionIds(merged);
      }

      final localOnly = local.difference(remote);
      if (localOnly.isNotEmpty) {
        final updates = <String, Object?>{
          for (final id in localOnly) '${_bookmarksPath(uid)}/$id': true,
        };
        await db.update(updates);
      }

      return merged;
    } catch (_) {
      return local;
    }
  }

  /// Toggles [questionId] locally and mirrors the change to Firebase.
  Future<Set<String>> toggleBookmark(
    String questionId, {
    String? uid,
    FirebaseDatabaseService? db,
  }) async {
    Set<String> updated;
    try {
      updated =
          await LocalStorageService.instance.toggleBookmarkedQuestion(questionId);
    } catch (_) {
      final current = loadLocal();
      if (!current.remove(questionId)) current.add(questionId);
      updated = current;
    }

    if (db != null && uid != null && uid.isNotEmpty && uid != 'anonymous') {
      final isNowBookmarked = updated.contains(questionId);
      try {
        if (isNowBookmarked) {
          await db.set('${_bookmarksPath(uid)}/$questionId', true);
        } else {
          await db.remove('${_bookmarksPath(uid)}/$questionId');
        }
      } catch (_) {}
    }
    return updated;
  }
}
