import 'package:intl/intl.dart';

import '../helpers/map_parsing.dart';

/// All timestamps are stored as UTC ISO-8601 strings and shown in local time.
extension DateTimeIso on DateTime {
  String toIsoUtc() => toUtc().toIso8601String();

  /// e.g. "Oct 7, 2026 2:15 AM" in the device's local time zone.
  String toDisplayDateTime() => DateFormat.yMMMd().add_jm().format(toLocal());

  /// e.g. "Oct 7, 2026" in the device's local time zone.
  String toDisplayDate() => DateFormat.yMMMd().format(toLocal());

  /// `yyyy-MM-dd` used for birth dates.
  String toDateOnly() => DateFormat('yyyy-MM-dd').format(this);
}

/// Parses a stored ISO string; returns null when absent or malformed.
DateTime? parseIso(Object? value) {
  final text = asNullableString(value);
  if (text == null) return null;
  return DateTime.tryParse(text)?.toUtc();
}

/// Current time in UTC.
DateTime nowUtc() => DateTime.now().toUtc();
