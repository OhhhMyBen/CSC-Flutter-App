import 'package:firebase_database/firebase_database.dart';

import '../core/helpers/firebase_guard.dart';
import '../core/helpers/map_parsing.dart';

/// Thin wrapper around Realtime Database. Values are normalised to plain Dart
/// types and every failure surfaces as an `AppException`.
class FirebaseDatabaseService {
  FirebaseDatabaseService({FirebaseDatabase? database})
      : _db = database ?? FirebaseDatabase.instance;

  static const String _tag = 'FirebaseDatabase';

  final FirebaseDatabase _db;

  /// Sentinel that Firebase Realtime Database replaces with its authoritative
  /// server epoch timestamp (milliseconds since epoch).
  Object get serverTimestamp => ServerValue.timestamp;

  /// Returns the current Firebase server time in UTC using `.info/serverTimeOffset`.
  Future<DateTime> getServerNow() {
    return guardFirebase(_tag, () async {
      final snapshot = await _db.ref('.info/serverTimeOffset').get();
      final offsetMs = (snapshot.value as num?)?.toInt() ?? 0;
      return DateTime.now().toUtc().add(Duration(milliseconds: offsetMs));
    });
  }

  /// Reads the value at [path] (null when it does not exist).
  Future<Object?> getValue(String path) {
    return guardFirebase(_tag, () async {
      final snapshot = await _db.ref(path).get();
      return snapshot.exists ? normalizeValue(snapshot.value) : null;
    });
  }

  /// Reads the map at [path] (null when it does not exist).
  Future<Map<String, dynamic>?> getMap(String path) async {
    final value = await getValue(path);
    return value is Map<String, dynamic> ? value : null;
  }

  Future<bool> exists(String path) {
    return guardFirebase(_tag, () async => (await _db.ref(path).get()).exists);
  }

  /// Reads children of [path] whose [child] equals [equalTo].
  Future<Map<String, dynamic>?> getByChild(
    String path,
    String child,
    Object equalTo,
  ) {
    return guardFirebase(_tag, () async {
      final snapshot = await _db
          .ref(path)
          .orderByChild(child)
          .equalTo(equalTo as dynamic)
          .get();
      if (!snapshot.exists) return null;
      final value = normalizeValue(snapshot.value);
      return value is Map<String, dynamic> ? value : null;
    });
  }

  Future<void> set(String path, Object? value) {
    return guardFirebase(_tag, () => _db.ref(path).set(value));
  }

  /// Atomic multi-path update. Keys are paths relative to the database root.
  Future<void> update(Map<String, Object?> updates) {
    return guardFirebase(_tag, () => _db.ref().update(updates));
  }

  Future<void> remove(String path) {
    return guardFirebase(_tag, () => _db.ref(path).remove());
  }

  /// Generates a unique push key under [path] without writing anything.
  String newKey(String path) => _db.ref(path).push().key!;

  /// Emits the normalised value at [path] whenever it changes.
  Stream<Object?> watch(String path) {
    return _db
        .ref(path)
        .onValue
        .map((event) => event.snapshot.exists ? normalizeValue(event.snapshot.value) : null);
  }

  /// Emits the map at [path] whenever it changes.
  Stream<Map<String, dynamic>?> watchMap(String path) {
    return watch(path).map((value) => value is Map<String, dynamic> ? value : null);
  }
}
