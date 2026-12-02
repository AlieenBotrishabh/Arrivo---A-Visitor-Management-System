import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'api.dart';

/// Who is signed in. The token is saved so the app stays signed in after a restart.
class Auth {
  static const _tokenKey = 'arrivo_token';

  static User? user;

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
}
