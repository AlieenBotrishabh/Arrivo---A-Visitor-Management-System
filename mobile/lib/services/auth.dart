import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'api.dart';

/// Who is signed in. The token is saved so the app stays signed in after a restart.
class Auth {
  static const _tokenKey = 'arrivo_token';
  static const _emailKey = 'arrivo_saved_email'; // "Remember me"
  static const _nameKey = 'arrivo_saved_name'; // shown on the unlock screen

  static User? user;

  /// True if a sign-in from last time is saved on this phone.
  static Future<bool> hasSavedSession() async =>
      (await SharedPreferences.getInstance()).getString(_tokenKey) != null;

  static Future<String?> savedName() async => (await SharedPreferences.getInstance()).getString(_nameKey);

  /// Signs in again with the saved token, if there is one.
  static Future<User?> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_tokenKey);
    if (saved == null) return null;

    Api.token = saved;
    try {
      user = User.fromJson(await Api.get('/auth/me'));
    } on ApiException catch (e) {
      Api.token = null;
      user = null;
      if (e.status == 401) await prefs.remove(_tokenKey);
    }
    return user;
  }

  static Future<User> login(String email, String password) async {
    final data = await Api.post('/auth/login', {'email': email, 'password': password});
    Api.token = data['token'];
    user = User.fromJson(data['user']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, Api.token!);
    await prefs.setString(_nameKey, user!.fullName);
    return user!;
  }

  static Future<void> logout() async {
    try {
      await Api.post('/auth/logout');
    } on ApiException {
      // Signing out locally is enough if the server can't be reached.
    }
    Api.token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  // ---------------------------------------------------------------- remember me
  static Future<String?> rememberedEmail() async => (await SharedPreferences.getInstance()).getString(_emailKey);

  /// Saves the email for next time, or forgets it when [email] is null.
  static Future<void> rememberEmail(String? email) async {
    final prefs = await SharedPreferences.getInstance();
    email == null ? await prefs.remove(_emailKey) : await prefs.setString(_emailKey, email);
  }

  // ---------------------------------------------------------------- forgot password
  /// Emails a 6-digit code. The server answers the same whether or not the email has an account.
  static Future<String> sendResetCode(String email) async =>
      (await Api.post('/auth/forgot-password', {'email': email}))['message'];

  static Future<String> resetPassword(String email, String code, String password) async =>
      (await Api.post('/auth/reset-password', {'email': email, 'code': code, 'password': password}))['message'];
}
