import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

/// Lightweight platform action bridge (`material0/actions`).
/// Degrades gracefully to false/null on web, desktop, or missing plugins.
class PlatformActions {
  const PlatformActions._();

  static const _channel = MethodChannel('material0/actions');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> dialPhone(String phone) async {
    if (!_isAndroid || phone.trim().isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('dialPhone', {
            'phone': phone.trim(),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sendSms(String phone) async {
    if (!_isAndroid || phone.trim().isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('sendSms', {
            'phone': phone.trim(),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> pickImage() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('pickImage');
    } catch (_) {
      return null;
    }
  }
}
