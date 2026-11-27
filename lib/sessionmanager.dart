import 'package:shared_preferences/shared_preferences.dart';

class SessionManager {
  // Session storage keys
  static const String _keyLoggedIn = 'is_logged_in';
  static const String _keyUserId = 'user_id';
  static const String _keyUserName = 'user_name';
  static const String _keyUserEmail = 'user_email';
  static const String _keyUserPhone = 'user_phone';
  static const String _keyUserRole = 'user_role';

  // Save authenticated user session
  static Future<void> saveSession({
    required int userId,
    required String fullName,
    required String email,
    required String phoneNumber,
    required String role,
  }) async {
    final normalizedRole = role.trim().toLowerCase();

    if (userId <= 0) {
      throw ArgumentError('Invalid user ID.');
    }

    if (normalizedRole != 'client' &&
        normalizedRole != 'professional') {
      throw ArgumentError('Invalid user role.');
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(_keyUserId, userId);
    await prefs.setString(_keyUserName, fullName.trim());
    await prefs.setString(_keyUserEmail, email.trim());
    await prefs.setString(_keyUserPhone, phoneNumber.trim());
    await prefs.setString(_keyUserRole, normalizedRole);
    await prefs.setBool(_keyLoggedIn, true);
  }

  // Check whether the user has a valid session
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();

    final loggedIn = prefs.getBool(_keyLoggedIn) ?? false;
    final userId = prefs.getInt(_keyUserId);
    final role = prefs.getString(_keyUserRole)?.toLowerCase();

    final validRole =
        role == 'client' || role == 'professional';

    if (!loggedIn || userId == null || userId <= 0 || !validRole) {
      return false;
    }

    return true;
  }

  // Get user ID
  static Future<int?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyUserId);
  }

  // Get user's full name
  static Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserName);
  }

  // Get email address
  static Future<String?> getUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserEmail);
  }

  // Get phone number
  static Future<String?> getUserPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserPhone);
  }

  // Get account role
  static Future<String?> getUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserRole)?.toLowerCase();
  }

  // Check whether user is a client
  static Future<bool> isClient() async {
    return await getUserRole() == 'client' && await isLoggedIn();
  }

  // Check whether user is a professional
  static Future<bool> isProfessional() async {
    return await getUserRole() == 'professional' && await isLoggedIn();
  }

  // Retrieve all user session information
  static Future<Map<String, dynamic>?> getUserData() async {
    final loggedIn = await isLoggedIn();

    if (!loggedIn) {
      return null;
    }

    final prefs = await SharedPreferences.getInstance();

    return {
      'id': prefs.getInt(_keyUserId),
      'fullName': prefs.getString(_keyUserName) ?? '',
      'email': prefs.getString(_keyUserEmail) ?? '',
      'phoneNumber': prefs.getString(_keyUserPhone) ?? '',
      'role': prefs.getString(_keyUserRole) ?? '',
      'isLoggedIn': true,
    };
  }

  // Update profile/session information
  static Future<void> updateSession({
    String? fullName,
    String? email,
    String? phoneNumber,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (fullName != null) {
      await prefs.setString(_keyUserName, fullName.trim());
    }

    if (email != null) {
      await prefs.setString(_keyUserEmail, email.trim());
    }

    if (phoneNumber != null) {
      await prefs.setString(_keyUserPhone, phoneNumber.trim());
    }
  }

  // Clear session during logout
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_keyLoggedIn);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyUserPhone);
    await prefs.remove(_keyUserRole);
  }
}
