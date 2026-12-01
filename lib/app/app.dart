import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/question_provider.dart';
import '../providers/settings_provider.dart';
import '../repositories/auth_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/question_repository.dart';
import '../repositories/user_repository.dart';
import '../services/firebase_auth_service.dart';
import '../services/firebase_database_service.dart';
import '../services/local_storage_service.dart';
import 'constants/app_constants.dart';
import 'constants/route_constants.dart';
import 'routes.dart';
import 'theme/app_theme.dart';

/// Root widget: wires services -> repositories -> providers (UI never talks to
/// Firebase directly).
class CscApp extends StatelessWidget {
  const CscApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Services
        Provider<LocalStorageService>.value(value: LocalStorageService.instance),
        Provider<FirebaseAuthService>(create: (_) => FirebaseAuthService()),
        Provider<FirebaseDatabaseService>(
          create: (_) => FirebaseDatabaseService(),
        ),
        // Repositories
        Provider<AuthRepository>(
          create: (c) => FirebaseAuthRepository(
            c.read<FirebaseAuthService>(),
            c.read<FirebaseDatabaseService>(),
          ),
        ),
        Provider<UserRepository>(
          create: (c) => FirebaseUserRepository(c.read<FirebaseDatabaseService>()),
        ),
        Provider<CategoryRepository>(
          create: (c) =>
              FirebaseCategoryRepository(c.read<FirebaseDatabaseService>()),
        ),
        Provider<QuestionRepository>(
          create: (c) =>
              FirebaseQuestionRepository(c.read<FirebaseDatabaseService>()),
        ),
        // Providers (state)
        ChangeNotifierProvider<AuthProvider>(
          lazy: false,
          create: (c) => AuthProvider(
            authRepository: c.read<AuthRepository>(),
            userRepository: c.read<UserRepository>(),
          )..init(),
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (c) => SettingsProvider(c.read<LocalStorageService>()),
        ),
        ChangeNotifierProvider<CategoryProvider>(
          create: (c) => CategoryProvider(
            categoryRepository: c.read<CategoryRepository>(),
          ),
        ),
        ChangeNotifierProvider<QuestionProvider>(
          create: (c) => QuestionProvider(
            questionRepository: c.read<QuestionRepository>(),
          ),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final isSystem = settings.appThemeMode == AppThemeMode.system;
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: isSystem
                ? AppTheme.light
                : AppTheme.forMode(settings.appThemeMode),
            darkTheme: AppTheme.dark,
            themeMode: isSystem ? ThemeMode.system : ThemeMode.light,
            initialRoute: RouteConstants.root,
            onGenerateRoute: AppRoutes.generateRoute,
          );
        },
      ),
    );
  }
}
