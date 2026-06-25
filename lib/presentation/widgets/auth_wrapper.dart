import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/routes/app_router.dart';
import '../providers/auth_provider.dart';
import '../screens/login_screen.dart';
import '../../domain/entities/employee_entity.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AUTH WRAPPER
//
// DESIGN:
//   AuthWrapper is the *gatekeeper* widget mounted at `/auth`.
//   It NEVER renders a dashboard inline — instead it uses imperative Navigator
//   calls to replace itself with the correct destination. This guarantees:
//     • A fresh route is pushed (no stale widget reuse)
//     • The back-stack is cleared so the user cannot swipe back to this screen
//     • Unauthenticated state always lands on LoginScreen
// ─────────────────────────────────────────────────────────────────────────────

class AuthWrapper extends ConsumerStatefulWidget {
  const AuthWrapper({super.key});

  @override
  ConsumerState<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends ConsumerState<AuthWrapper> {
  bool _hasNavigated = false; // guard against double-navigation

  @override
  void initState() {
    super.initState();
    // Trigger session check if the provider hasn't started yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = ref.read(authProvider);
      if (current is AuthInitial) {
        ref.read(authProvider.notifier).checkCurrentSession();
      }
    });
  }

  void _navigate(String routeName, {Object? arguments}) {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        routeName,
        (_) => false,          // clear entire back-stack
        arguments: arguments,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Re-arm the navigation guard whenever auth state changes so that
    // a logout → re-login cycle navigates correctly.
    ref.listen<AuthState>(authProvider, (previous, next) {
      _hasNavigated = false; // reset for each new state transition
      _redirect(next);
    });

    // Also evaluate the current state immediately (covers initial build).
    _redirect(ref.watch(authProvider));

    // Show a neutral loading scaffold while we wait for the redirect.
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }

  void _redirect(AuthState state) {
    switch (state) {
      case AuthInitial():
      case AuthLoading():
        // Still checking — keep showing the loader.
        break;

      case Unauthenticated():
      case AuthError():
        _navigate(LoginScreen.routeName);

      case Authenticated(:final employee):
        final destination = employee.role == EmployeeRole.admin
            ? Routes.adminDashboard
            : Routes.empDashboard;
        _navigate(destination, arguments: employee.id);
    }
  }
}



