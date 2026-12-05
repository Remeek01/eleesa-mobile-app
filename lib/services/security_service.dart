import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:screen_protector/screen_protector.dart';

class SecurityService {
  static const _storage = FlutterSecureStorage();
  static final _localAuth = LocalAuthentication();

  static Future<void> saveSessionToken(String token) =>
      _storage.write(key: 'eleesa_jwt_token', value: token);

  static Future<String?> readSessionToken() =>
      _storage.read(key: 'eleesa_jwt_token');

  static Future<void> clearAllOnLogout() => _storage.deleteAll();

  /// Blocks screenshots & blurs recent-apps preview on mobile
  static Future<void> enableScreenShield() async {
    if (kIsWeb) return;
    await ScreenProtector.preventScreenshotOn();
    await ScreenProtector.protectDataLeakageWithBlur();
  }

  static Future<void> disableScreenShield() async {
    if (kIsWeb) return;
    await ScreenProtector.preventScreenshotOff();
    await ScreenProtector.protectDataLeakageWithBlurOff();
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