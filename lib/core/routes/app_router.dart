import 'package:flutter/material.dart';

import '../../domain/entities/employee_entity.dart';
import '../../presentation/screens/admin/admin_dashboard_screen.dart';
import '../../presentation/screens/admin/live_map_screen.dart';
import '../../presentation/screens/employee/dashboard_screen.dart';
import '../../presentation/screens/employee/history_screen.dart';
import '../../presentation/screens/employee/profile_screen.dart';
import '../../presentation/screens/face_capture_screen.dart';
import '../../presentation/screens/leave_history_screen.dart';
import '../../presentation/screens/leave_request_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/splash_screen.dart';
import '../../presentation/widgets/auth_wrapper.dart';

// ═════════════════════════════════════════════════════════════════════════════
// ROUTE NAMES (single source of truth)
// ═════════════════════════════════════════════════════════════════════════════

abstract final class Routes {
  static const splash          = '/';
  static const login           = '/login';
  static const authWrapper     = '/auth';
  // Employee
  static const empDashboard    = '/employee/dashboard';
  static const empHistory      = '/employee/history';
  static const empProfile      = '/employee/profile';
  static const leaveRequest    = '/employee/leave-request';
  static const leaveHistory    = '/employee/leave-history';
  // Shared
  static const faceCapture     = '/face-capture';
  // Admin
  static const adminDashboard  = '/admin/dashboard';
  static const adminLiveMap    = '/admin/live-map';
}

// ═════════════════════════════════════════════════════════════════════════════
// APP ROUTER
// ═════════════════════════════════════════════════════════════════════════════

/// Central router for the Factory Attendance app.
///
/// Exposes a [navigatorKey] so that [NotificationService] can push routes
/// without a [BuildContext]. Provides [onGenerateRoute] for type-safe argument
/// passing and [rbacRoute] for role-based initial route resolution.
class AppRouter {
  AppRouter._();

  /// Global navigator key – attach to [MaterialApp.navigatorKey].
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Route observer – attach to [MaterialApp.navigatorObservers].
  ///
  /// Screens that need to react to being resumed after a pop (e.g. reload
  /// stale data) should mixin [RouteAware] and subscribe in [didChangeDependencies].
  static final RouteObserver<ModalRoute<void>> routeObserver =
      RouteObserver<ModalRoute<void>>();

  /// Resolves the correct home screen based on the employee's [role].
  ///
  /// Admin → [AdminDashboardScreen]
  /// Everyone else → [EmployeeDashboardScreen]
  static String rbacInitialRoute(EmployeeRole role) {
    return role == EmployeeRole.admin
        ? Routes.adminDashboard
        : Routes.empDashboard;
  }

  // ── Route map ──────────────────────────────────────────────────────────────

  static Map<String, WidgetBuilder> get routes => {
    Routes.splash:     (_) => const SplashScreen(),
    Routes.login:      (_) => const LoginScreen(),
    Routes.authWrapper:(_) => const AuthWrapper(),
    Routes.faceCapture:(_) => const FaceCaptureScreen(),
    // Admin
    Routes.adminDashboard: (_) => const AdminDashboardScreen(),
    Routes.adminLiveMap:   (_) => const LiveMapScreen(),
  };

  // ── onGenerateRoute (for routes that need typed arguments) ─────────────────

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final args = settings.arguments;

    switch (settings.name) {
      // ── Employee Dashboard ──────────────────────────────────────────────
      case Routes.empDashboard:
        final employeeId = args is String ? args : '';
        return _slide(EmployeeDashboardScreen(employeeId: employeeId), settings);

      // ── Employee History ────────────────────────────────────────────────
      case Routes.empHistory:
        final employeeId = args is String ? args : '';
        return _slide(HistoryScreen(employeeId: employeeId), settings);

      // ── Employee Profile ────────────────────────────────────────────────
      case Routes.empProfile:
        if (args is EmployeeEntity) {
          return _slide(ProfileScreen(employee: args), settings);
        }
        return _error(settings);

      // ── Leave Request ───────────────────────────────────────────────────
      case Routes.leaveRequest:
        final employeeId = args is String ? args : '';
        return _slide(LeaveRequestScreen(employeeId: employeeId), settings);

      // ── Leave History ───────────────────────────────────────────────────
      case Routes.leaveHistory:
        final employeeId = args is String ? args : '';
        return _slide(LeaveHistoryScreen(employeeId: employeeId), settings);

      default:
        return _error(settings);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Slide-from-right page transition.
  static PageRouteBuilder<T> _slide<T>(
      Widget page, RouteSettings settings) {
    return PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, anim, __, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end:   Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 280),
    );
  }

  static MaterialPageRoute<void> _error(RouteSettings settings) {
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => Scaffold(
        body: Center(
          child: Text(
            'Route not found: ${settings.name}',
            style: const TextStyle(color: Colors.red),
          ),
        ),
      ),
    );
  }

  /// Push a named route from outside a [BuildContext] (e.g. notification tap).
  static Future<T?> push<T>(String routeName, {Object? arguments}) {
    return navigatorKey.currentState!
        .pushNamed<T>(routeName, arguments: arguments);
  }

  /// Replace the current route (e.g. after login).
  static Future<T?> pushReplacement<T>(String routeName, {Object? arguments}) {
    return navigatorKey.currentState!
        .pushReplacementNamed<T, void>(routeName, arguments: arguments);
  }

  /// Push and clear the entire back stack (e.g. after logout).
  static Future<T?> pushAndClearStack<T>(String routeName,
      {Object? arguments}) {
    return navigatorKey.currentState!.pushNamedAndRemoveUntil<T>(
      routeName,
      (_) => false,
      arguments: arguments,
    );
  }
}
