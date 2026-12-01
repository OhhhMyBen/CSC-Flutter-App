/// Central application constants and configurable defaults.
///
/// Values that may later be overridden from `/appSettings` in Firebase are
/// marked "configurable".
class AppConstants {
  const AppConstants._();

  static const String appName = 'CSC Reviewer';

  /// Default number of questions per exam (configurable).
  static const int questionsPerExam = 20;

  /// Upper limit a student may choose for a single session (configurable).
  static const int maxQuestionsPerExam = 50;

  /// Seconds allowed per question in Mock Exam mode (configurable).
  static const int mockSecondsPerQuestion = 25;

  /// Consecutive correct review answers needed to master a weak topic
  /// (configurable).
  static const int masteryThreshold = 2;

  /// Exact length of a registration code.
  static const int registrationCodeLength = 20;

  /// Valid answer keys for a question.
  static const List<String> choiceKeys = ['A', 'B', 'C', 'D'];

  static const List<String> difficulties = ['easy', 'medium', 'hard'];

  static const List<String> professions = [
    'Student',
    'Graduate',
    'Working',
    'Other',
  ];

  /// Maximum time to wait for a Firebase operation before failing.
  static const Duration networkTimeout = Duration(seconds: 15);

  /// Minimum age required to register.
  static const int minimumAge = 13;

  // Readiness score weights (configurable, must sum to 1.0).
  static const double readinessAccuracyWeight = 0.50;
  static const double readinessCategoryBalanceWeight = 0.25;
  static const double readinessConsistencyWeight = 0.15;
  static const double readinessWeakTopicWeight = 0.10;
}
