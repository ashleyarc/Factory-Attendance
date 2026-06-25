import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';
import 'core/themes/app_theme.dart';
import 'core/routes/app_router.dart';
import 'core/services/notification_service.dart';
import 'data/repositories/auth_repository_impl.dart';

/// Application entry point.
///
/// Initializes Firebase, local notifications/FCM, seeds dummy employees, and starts the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with auto-generated options
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize Notification Service
  try {
    await NotificationService.instance.init();
  } catch (e) {
    debugPrint('Failed to initialize NotificationService: $e');
  }

  await initializeDateFormatting('id_ID', null);

  // Seed dummy employee accounts for local/demo environment
  try {
    final authRepo = AuthRepositoryImpl();
    await authRepo.seedDummyEmployees();
  } catch (e) {
    debugPrint('Failed to seed dummy employees: $e');
  }

  runApp(
    // ProviderScope is the root Riverpod container
    const ProviderScope(child: FactoryAttendanceApp()),
  );
}

/// Root widget of the Factory Attendance application.
class FactoryAttendanceApp extends StatelessWidget {
  const FactoryAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Factory Attendance',
      debugShowCheckedModeBanner: false,

      // ── Theme ─────────────────────────────────────────────────────────────
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,

      // ── Routing ───────────────────────────────────────────────────────────
      navigatorKey: AppRouter.navigatorKey,
      // '/' ensures only ONE route is in the initial stack.
      // Using '/auth' would cause Flutter to also push '/' (SplashScreen)
      // underneath it, triggering a double checkCurrentSession() race.
      initialRoute: Routes.splash,
      routes: AppRouter.routes,
      onGenerateRoute: AppRouter.onGenerateRoute,
      navigatorObservers: [AppRouter.routeObserver],
    );
  }
}

