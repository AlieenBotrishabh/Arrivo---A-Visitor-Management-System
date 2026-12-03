import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fingerprint / face unlock. The sign-in token stays on the phone; when this is on,
/// the app asks for a fingerprint or face before using it.
class Biometrics {
  static final _auth = LocalAuthentication();
  static const _key = 'arrivo_biometric'; // true = on, false = said no, missing = not asked yet

  /// True if the phone has a fingerprint or face enrolled.
  static Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// The person's choice: true (on), false (no thanks) or null (not asked yet).
  static Future<bool?> choice() async => (await SharedPreferences.getInstance()).getBool(_key);

  static Future<void> setEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(_key, enabled);

  /// Shows the system fingerprint / face prompt. The phone's PIN also works as a fallback.
  static Future<bool> unlock() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock Arrivo',
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false; // cancelled, locked out, or not available
    }
  }
}
