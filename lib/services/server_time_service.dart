import 'package:flutter/foundation.dart';

import 'firebase_database_service.dart';

/// Provides a server-synced UTC clock so streak and daily quiz calculations
/// are resistant to device clock or timezone tampering.
class ServerTimeService {
  ServerTimeService._();

  static final ServerTimeService instance = ServerTimeService._();

  /// Difference `serverUtc - deviceUtc` cached after the latest sync.
  Duration _offset = Duration.zero;
  bool _synced = false;

  /// Fixed canonical timezone offset (UTC+8, Philippine Standard Time) so
  /// changing a phone's timezone cannot shift daily quiz/streak boundaries.
  static const Duration canonicalOffset = Duration(hours: 8);

  bool get isSynced => _synced;

  /// Current server-adjusted time in UTC (falls back to device UTC if never synced).
  DateTime nowUtc() => DateTime.now().toUtc().add(_offset);

  /// Current server-adjusted calendar date/time in canonical UTC+8.
  DateTime nowCanonical() => nowUtc().add(canonicalOffset);

  /// Syncs the cached offset against Firebase's `.info/serverTimeOffset` and
  /// returns the authoritative server UTC time.
  Future<DateTime> getTrustedNow({FirebaseDatabaseService? db}) async {
    if (db == null) return nowUtc();
    try {
      final serverUtc = await db.getServerNow();
      _offset = serverUtc.difference(DateTime.now().toUtc());
      _synced = true;
      return serverUtc;
    } catch (_) {
      return nowUtc();
    }
  }

  /// Derives a canonical date-time from a server-written epoch timestamp (ms)
  /// if present, otherwise returns null.
  static DateTime? fromServerEpochMs(Object? value) {
    if (value is int && value > 0) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
          .add(canonicalOffset);
    }
    if (value is num && value > 0) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true)
          .add(canonicalOffset);
    }
    return null;
  }

  /// Test hook to reset cached server offset between unit tests.
  @visibleForTesting
  void resetForTesting() {
    _offset = Duration.zero;
    _synced = false;
  }
}
