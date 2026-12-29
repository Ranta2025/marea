import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

abstract class Privacy {
  /// Whether the phone has a fingerprint, face, PIN or pattern set.
  Future<bool> canLock();
  Future<bool> unlock();

  /// Hides the app from screenshots and from the recent apps.
  Future<void> setSecure(bool on);
}

class DevicePrivacy implements Privacy {
  final _auth = LocalAuthentication();
  static const _channel = MethodChannel('marea/privacy');

  @override
  Future<bool> canLock() => _auth.isDeviceSupported();

  @override
  Future<bool> unlock() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Desbloquea Marea',
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false; // Cancelled or unavailable: she can try again.
    }
  }

  @override
  Future<void> setSecure(bool on) =>
      _channel.invokeMethod('setSecure', {'on': on});
}
