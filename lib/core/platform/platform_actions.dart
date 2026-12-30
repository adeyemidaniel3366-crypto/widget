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

  /// Opens the phone's gallery and returns local copies of the chosen
  /// photos. Null when there is no gallery here (web, desktop); empty
  /// when the user backed out.
  static Future<List<String>?> pickImages({int max = 1}) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('pickImages', {
        'max': max,
      });
      return [
        for (final p in raw ?? const [])
          if (p is String && p.isNotEmpty) p,
      ];
    } catch (_) {
      return null;
    }
  }
}
