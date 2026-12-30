import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

/// The home-screen widget that was tapped: Android's number for it, its
/// size, and the saved widget it shows, or null while it is blank.
typedef OpenedSlot = ({int slot, String size, String? instanceId});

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
  /// Copies are scaled to at most [maxSide] pixels.
  static Future<List<String>?> pickImages({
    int max = 1,
    int maxSide = 1600,
  }) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('pickImages', {
        'max': max,
        'maxSide': maxSide,
      });
      return [
        for (final p in raw ?? const [])
          if (p is String && p.isNotEmpty) p,
      ];
    } catch (_) {
      return null;
    }
  }

  /// Opens [url] in the phone's browser.
  static Future<bool> openWebPage(String url) =>
      _ask('openWebPage', {'url': url});

  /// Saves a photo to the phone's gallery. False where the phone is too
  /// old to do that without access to all files.
  static Future<bool> savePicture(Uint8List bytes, String name) =>
      _ask('savePicture', {'bytes': bytes, 'name': name});

  /// Sets a photo, from memory or a file, as the phone's wallpaper.
  static Future<bool> setWallpaper({
    Uint8List? bytes,
    String? path,
    required bool home,
    required bool lock,
  }) => _ask('setWallpaper', {
    'bytes': bytes,
    'path': path,
    'home': home,
    'lock': lock,
  });

  /// Asks the launcher for a new home-screen widget of [size] that shows
  /// the saved widget [instanceId]. False when it cannot be asked.
  static Future<bool> pinWidget({
    required String size,
    required String instanceId,
  }) => _ask('pinWidget', {'size': size, 'instance': instanceId});

  /// The home-screen widget whose tap opened the app. Given once.
  static Future<OpenedSlot?> takeOpenedSlot() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'takeOpenedSlot',
      );
      if (raw case {'slot': final int slot, 'size': final String size}) {
        final instance = raw['instance'];
        return (
          slot: slot,
          size: size,
          instanceId: instance is String ? instance : null,
        );
      }
    } catch (_) {
      // Not opened from a widget.
    }
    return null;
  }

  static Future<bool> _ask(String method, Map<String, Object?> args) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } catch (_) {
      return false;
    }
  }
}
