/// Shared active/inactive state for categories and questions.
/// Content is soft-deleted by setting it to [inactive].
enum ContentStatus {
  active,
  inactive;

  String get value => name;

  static ContentStatus fromValue(
    Object? value, {
    ContentStatus fallback = ContentStatus.active,
  }) {
    switch (value?.toString().toLowerCase()) {
      case 'active':
        return active;
      case 'inactive':
        return inactive;
      default:
        return fallback;
    }
  }
}
