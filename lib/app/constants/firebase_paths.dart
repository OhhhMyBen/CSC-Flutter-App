/// Single source of truth for every Realtime Database path.
///
/// Never write path string literals anywhere else in the code base.
class FirebasePaths {
  const FirebasePaths._();

  static const String users = 'users';
  static const String usernames = 'usernames';
  static const String emails = 'emails';
  static const String registrationCodes = 'registrationCodes';
  static const String activationKeys = 'activation_keys';
  static const String categories = 'categories';
  static const String questions = 'questions';
  static const String examSessions = 'examSessions';
  static const String examResults = 'examResults';
  static const String userProgress = 'userProgress';
  static const String weakTopics = 'weakTopics';
  static const String questionReports = 'questionReports';
  static const String leaderboard = 'leaderboard';
  static const String appSettings = 'appSettings';
  static const String auditLogs = 'auditLogs';
  static const String reviewSchedules = 'reviewSchedules';
  static const String history = 'history';

  static String user(String uid) => '$users/$uid';

  static String username(String username) =>
      '$usernames/${username.trim().toLowerCase()}';

  static String email(String email) => '$emails/${encodeEmail(email)}';

  static String registrationCode(String code) => '$registrationCodes/$code';
  static String activationKey(String code) => '$activationKeys/$code';

  static String category(String categoryId) => '$categories/$categoryId';

  static String questionsOf(String category) => '$questions/$category';

  static String question(String category, String questionId) =>
      '$questions/$category/$questionId';

  static String examResult(String resultId) => '$examResults/$resultId';

  static String progressOf(String uid) => '$userProgress/$uid';

  static String weakTopicsOf(String uid) => '$weakTopics/$uid';

  static String weakTopic(String uid, String questionId) =>
      '$weakTopics/$uid/$questionId';

  static String report(String reportId) => '$questionReports/$reportId';

  static String leaderboardEntry(String uid) => '$leaderboard/$uid';

  static String monthlyLeaderboard(String monthKey) => '$leaderboard/$monthKey';

  static String monthlyLeaderboardEntry(String monthKey, String uid) =>
      '$leaderboard/$monthKey/$uid';

  static String auditLog(String logId) => '$auditLogs/$logId';

  static String historySession(String parentKey, String sessionId) =>
      '$history/$parentKey/$sessionId';

  /// Realtime Database keys cannot contain `. $ # [ ] /`.
  /// Emails are lower-cased and `.` is replaced with `,`.
  static String encodeEmail(String email) =>
      email.trim().toLowerCase().replaceAll('.', ',');
}
