import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class SecurityService {
  static const _storage = FlutterSecureStorage();
  static final _localAuth = LocalAuthentication();
  static const _screenShieldChannel =
      MethodChannel('com.eleesa.eleesa_app/screen_shield');

  static Future<void> saveSessionToken(String token) =>
      _storage.write(key: 'eleesa_jwt_token', value: token);

  static Future<String?> readSessionToken() =>
      _storage.read(key: 'eleesa_jwt_token');

  static Future<void> clearAllOnLogout() => _storage.deleteAll();

  /// Blocks screenshots & blurs recent-apps preview on mobile
  static Future<void> enableScreenShield() async {
    if (kIsWeb) return;
    try {
      await _screenShieldChannel.invokeMethod<void>('enable');
    } catch (_) {}
  }

  static Future<void> disableScreenShield() async {
    if (kIsWeb) return;
    try {
      await _screenShieldChannel.invokeMethod<void>('disable');
    } catch (_) {}
  }

  /// Biometric / Device PIN gate for Study Locker & HoD actions
  static Future<bool> authenticateUser({
    String reason = 'Verify your identity to access protected ELEESA data',
  }) async {
    if (kIsWeb) return true;
    try {
      final canCheck = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!canCheck) return true;
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
    } catch (_) {
      return false;
    }
  }
}