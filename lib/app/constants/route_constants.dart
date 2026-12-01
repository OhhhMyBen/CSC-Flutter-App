/// All named routes used by the app.
class RouteConstants {
  const RouteConstants._();

  static const String root = '/';
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  // Student
  static const String home = '/home';
  static const String practice = '/practice';
  static const String practiceResult = '/practice/result';
  static const String mockExam = '/mock-exam';
  static const String mockExamResult = '/mock-exam/result';
  static const String progress = '/progress';
  static const String weakTopics = '/weak-topics';
  static const String readiness = '/readiness';
  static const String profile = '/profile';

  // Admin
  static const String admin = '/admin';
  static const String adminUsers = '/admin/users';
  static const String adminRegistrationCodes = '/admin/registration-codes';
  static const String adminCategories = '/admin/categories';
  static const String adminQuestions = '/admin/questions';
  static const String adminQuestionImport = '/admin/questions/import';
  static const String adminReports = '/admin/reports';
  static const String adminLeaderboard = '/admin/leaderboard';
  static const String adminDatabase = '/admin/database';
}
