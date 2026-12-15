import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/startup_error_app.dart';
import 'core/helpers/app_logger.dart';
import 'firebase_options.dart';
import 'services/local_storage_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Route framework and platform errors through the redacting logger.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error('Flutter', details.exceptionAsString(),
        stackTrace: details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('Platform', 'Uncaught error', error: error, stackTrace: stack);
    return true;
  };

  // Firebase and local storage must be ready before anything touches them.
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await LocalStorageService.instance.init();
    await NotificationService.instance.init();
  } catch (e, st) {
    AppLogger.error('Startup', 'Initialization failed', error: e, stackTrace: st);
    runApp(const StartupErrorApp(onRetry: main));
    return;
  }

  runApp(const CscApp());
}
