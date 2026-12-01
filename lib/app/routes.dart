import 'package:flutter/material.dart';

import '../features/admin/categories/category_management_screen.dart';
import '../features/admin/database/database_manager_screen.dart';
import '../features/admin/questions/question_import_screen.dart';
import '../features/admin/questions/question_list_screen.dart';
import '../features/auth/forgot_password/forgot_password_screen.dart';
import '../features/auth/register/register_screen.dart';
import '../features/splash/auth_gate.dart';
import '../features/student/home/home_screen.dart';
import '../models/user_model.dart';
import '../widgets/empty_state.dart';
import 'constants/route_constants.dart';
import 'route_guard.dart';

/// Central route table. Protected screens are wrapped in [RouteGuard];
/// later phases add their routes here (admin routes use
/// `RouteGuard(requiredRole: UserRole.admin, ...)`).
class AppRoutes {
  const AppRoutes._();

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case RouteConstants.root:
      case RouteConstants.splash:
        return _page(settings, const AuthGate());
      // Public auth screens (no guard: used while signed out).
      case RouteConstants.register:
        return _page(settings, const RegisterScreen());
      case RouteConstants.forgotPassword:
        return _page(settings, const ForgotPasswordScreen());
      case RouteConstants.home:
        return _page(settings, const RouteGuard(child: HomeScreen()));

      // Admin routes
      case RouteConstants.adminCategories:
        return _page(
          settings,
          const RouteGuard(
            requiredRole: UserRole.admin,
            child: CategoryManagementScreen(),
          ),
        );
      case RouteConstants.adminQuestions:
        return _page(
          settings,
          const RouteGuard(
            requiredRole: UserRole.admin,
            child: QuestionListScreen(),
          ),
        );
      case RouteConstants.adminQuestionImport:
        return _page(
          settings,
          const RouteGuard(
            requiredRole: UserRole.admin,
            child: QuestionImportScreen(),
          ),
        );
      case RouteConstants.adminDatabase:
        return _page(
          settings,
          const RouteGuard(
            requiredRole: UserRole.admin,
            child: DatabaseManagerScreen(),
          ),
        );
      default:
        return _page(settings, _NotFoundScreen(routeName: settings.name));
    }
  }

  static MaterialPageRoute<dynamic> _page(RouteSettings settings, Widget child) {
    return MaterialPageRoute<dynamic>(settings: settings, builder: (_) => child);
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({this.routeName});

  final String? routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: EmptyState(
        icon: Icons.search_off,
        message: 'The page ${routeName ?? ''} does not exist.',
        action: FilledButton(
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
          child: const Text('Go back'),
        ),
      ),
    );
  }
}
