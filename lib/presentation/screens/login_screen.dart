import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/routes/app_router.dart';
import '../../core/themes/app_colors.dart';
import '../../core/utils/validator.dart';
import '../providers/auth_provider.dart';

/// Login screen for employee authentication.
///
/// Integrates with [authProvider] to perform real Firebase authentication.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  static const routeName = '/login';

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _loadRememberedCredentials();
  }

  Future<void> _loadRememberedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool('remember_me') ?? false;
    if (remember) {
      final employeeId = prefs.getString('remembered_id') ?? '';
      final password = prefs.getString('remembered_password') ?? '';
      setState(() {
        _rememberMe = true;
        _idController.text = employeeId;
        _passwordController.text = password;
      });
    }
  }

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // FocusScope is used to dismiss keyboard on login attempt
    FocusScope.of(context).unfocus();

    final employeeId = _idController.text.trim();
    final password = _passwordController.text;

    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setBool('remember_me', true);
      await prefs.setString('remembered_id', employeeId);
      await prefs.setString('remembered_password', password);
    } else {
      await prefs.setBool('remember_me', false);
      await prefs.remove('remembered_id');
      await prefs.remove('remembered_password');
    }

    await ref.read(authProvider.notifier).login(
          employeeId,
          password,
        );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isLoading = authState is AuthLoading;

    // Listen to changes in the authentication state to route or show errors
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next is Authenticated) {
        Navigator.of(context).pushReplacementNamed(
          Routes.authWrapper,
          arguments: next.employee.id,
        );
      } else if (next is AuthError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.failure.message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });


    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Header ──────────────────────────────────────────────
                  const Icon(Icons.factory_rounded,
                      size: 72, color: Colors.white),
                  const SizedBox(height: 16),
                  const Text(
                    'Factory Attendance',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Masuk ke akun karyawan Anda',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 36),

                  // ── Card ─────────────────────────────────────────────────
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Employee ID
                            TextFormField(
                              key: const ValueKey('employee-id-field'),
                              controller: _idController,
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'ID Karyawan',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              validator: AppValidator.employeeId,
                              enabled: !isLoading,
                            ),
                            const SizedBox(height: 16),

                            // Password
                            TextFormField(
                              key: const ValueKey('password-field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => isLoading ? null : _onLogin(),
                              decoration: InputDecoration(
                                labelText: 'Kata Sandi',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                              validator: AppValidator.password,
                              enabled: !isLoading,
                            ),
                            const SizedBox(height: 16),

                             // Remember Me Checkbox
                             GestureDetector(
                               onTap: () {
                                 setState(() {
                                   _rememberMe = !_rememberMe;
                                 });
                               },
                               behavior: HitTestBehavior.opaque,
                               child: Padding(
                                 padding: const EdgeInsets.symmetric(vertical: 4.0),
                                 child: Row(
                                   mainAxisSize: MainAxisSize.min,
                                   children: [
                                     SizedBox(
                                       height: 20,
                                       width: 20,
                                       child: Checkbox(
                                         value: _rememberMe,
                                         activeColor: AppColors.accent,
                                         checkColor: Colors.white,
                                         materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                         visualDensity: VisualDensity.compact,
                                         onChanged: (val) {
                                           setState(() {
                                             _rememberMe = val ?? false;
                                           });
                                         },
                                       ),
                                     ),
                                     const SizedBox(width: 8),
                                     Text(
                                       'Ingat Saya',
                                       style: TextStyle(
                                         color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                                         fontSize: 13,
                                         fontWeight: FontWeight.w600,
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                             ),
                             const SizedBox(height: 20),

                            // Login button
                            ElevatedButton(
                              key: const ValueKey('login-button'),
                              onPressed: isLoading ? null : _onLogin,
                              child: isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Masuk'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
