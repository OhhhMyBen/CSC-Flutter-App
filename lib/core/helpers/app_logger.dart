import 'dart:developer' as developer;

/// Structured development logger. Sensitive values are redacted so passwords
/// and tokens can never reach the console by accident.
class AppLogger {
  const AppLogger._();

  static final RegExp _sensitive = RegExp(
    r'(password|passwd|token|secret|apikey|api_key)\s*[:=]\s*[^\s,}]+',
    caseSensitive: false,
  );

  /// Removes sensitive key/value pairs from [text].
  static String redact(String text) =>
      text.replaceAllMapped(_sensitive, (m) => '${m.group(1)}=<redacted>');

  static void info(String tag, String message) =>
      _log('INFO', tag, message, level: 800);

  static void warn(String tag, String message) =>
      _log('WARN', tag, message, level: 900);

  static void error(
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log('ERROR', tag, message, level: 1000, error: error, stackTrace: stackTrace);
  }

  static void _log(
    String severity,
    String tag,
    String message, {
    required int level,
    Object? error,
    StackTrace? stackTrace,
  }) {
    developer.log(
      redact(message),
      name: 'CSC/$tag',
      level: level,
      error: error == null ? null : redact(error.toString()),
      stackTrace: stackTrace,
    );
  }
}
