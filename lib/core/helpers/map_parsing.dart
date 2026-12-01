/// Helpers for reading loosely-typed Realtime Database values safely.
///
/// Realtime Database returns `Map<Object?, Object?>` and may return a `List`
/// for integer-keyed data, so values are normalised before being parsed into
/// models. Missing/invalid values never throw.
Map<String, dynamic> toStringMap(Object? value) {
  if (value is Map) {
    return value.map((key, v) => MapEntry(key.toString(), normalizeValue(v)));
  }
  return <String, dynamic>{};
}

/// Recursively converts maps/lists returned by Firebase into plain Dart types.
Object? normalizeValue(Object? value) {
  if (value is Map) return toStringMap(value);
  if (value is List) return value.map(normalizeValue).toList();
  return value;
}

List<String> toStringList(Object? value) {
  if (value == null) return const <String>[];
  final result = <String>[];
  void extract(Object? item) {
    if (item == null) return;
    if (item is List) {
      for (final e in item) {
        extract(e);
      }
    } else if (item is Map) {
      for (final v in item.values) {
        extract(v);
      }
    } else {
      final str = item.toString().trim();
      if (str.isNotEmpty) result.add(str);
    }
  }

  extract(value);
  return result;
}

String asString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

String? asNullableString(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

int asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double asDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

bool asBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  return fallback;
}
