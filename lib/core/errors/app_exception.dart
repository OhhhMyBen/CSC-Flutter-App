/// A user-presentable error. Repositories and services throw this instead of
/// raw Firebase exceptions so the UI never shows technical messages.
class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});

  /// Friendly message safe to show to the user.
  final String message;

  /// Machine-readable code (e.g. `permission-denied`, `network`).
  final String? code;

  /// Original error, kept for logging only. Never shown to the user.
  final Object? cause;

  @override
  String toString() => 'AppException(${code ?? 'unknown'}): $message';
}
