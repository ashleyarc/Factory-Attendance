import 'package:shared_preferences/shared_preferences.dart';

class AuthPreferences {
  static const String _employeeIdKey = 'employee_id';
  static const String _rememberMeKey = 'remember_me';

  /// Save employee id and remember flag.
  static Future<void> saveEmployeeId(String employeeId, {bool rememberMe = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_employeeIdKey, employeeId);
    await prefs.setBool(_rememberMeKey, rememberMe);
  }

  /// Retrieve stored employee id if remember flag is true.
  static Future<String?> getEmployeeId() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_rememberMeKey) ?? false;
    if (!remember) return null;
    return prefs.getString(_employeeIdKey);
  }

  /// Clear stored credentials.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_employeeIdKey);
    await prefs.remove(_rememberMeKey);
  }
}
