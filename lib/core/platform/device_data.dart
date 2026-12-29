import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DeviceMediaState {
  const DeviceMediaState({
    this.hasAccess = false,
    this.hasSession = false,
    this.title = '',
    this.artist = '',
    this.playing = false,
    this.durationSeconds = 0,
    this.positionSeconds = 0,
  });

  final bool hasAccess;
  final bool hasSession;
  final String title;
  final String artist;
  final bool playing;
  final int durationSeconds;
  final int positionSeconds;

  factory DeviceMediaState.fromMap(Map<Object?, Object?> map) =>
      DeviceMediaState(
        hasAccess: map['hasAccess'] == true,
        hasSession: map['hasSession'] == true,
        title: map['title'] is String ? map['title'] as String : '',
        artist: map['artist'] is String ? map['artist'] as String : '',
        playing: map['playing'] == true,
        durationSeconds: map['durationSeconds'] is num
            ? (map['durationSeconds'] as num).toInt()
            : 0,
        positionSeconds: map['positionSeconds'] is num
            ? (map['positionSeconds'] as num).toInt()
            : 0,
      );
}

class InstalledApp {
  const InstalledApp({required this.label, required this.packageName});
  final String label;
  final String packageName;
}

class DeviceCalendarEvent {
  const DeviceCalendarEvent({
    required this.title,
    required this.start,
    required this.allDay,
  });
  final String title;
  final DateTime start;
  final bool allDay;
}

class DeviceSystemToggles {
  const DeviceSystemToggles({
    this.wifi,
    this.data,
    this.location,
    this.torch = false,
  });
  final bool? wifi;
  final bool? data;
  final bool? location;
  final bool torch;
}

/// Platform bridge for device-sourced widget data (`material0/device_data`
/// and `material0/actions`). Safely returns empty/null on web, desktop, or tests.
class DeviceDataBridge {
  const DeviceDataBridge._();

  static const _dataChannel = MethodChannel('material0/device_data');
  static const _actionsChannel = MethodChannel('material0/actions');

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<List<InstalledApp>> getInstalledApps() async {
    if (!isAndroid) return const [];
    try {
      final raw = await _dataChannel.invokeMethod<List<Object?>>(
        'getInstalledApps',
      );
      if (raw == null) return const [];
      return [
        for (final item in raw)
          if (item is Map &&
              item['label'] is String &&
              item['packageName'] is String)
            InstalledApp(
              label: item['label'] as String,
              packageName: item['packageName'] as String,
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<({double lat, double lon})?> getDeviceLocation() async {
    if (!isAndroid) return null;
    try {
      final raw = await _dataChannel.invokeMethod<Map<Object?, Object?>>(
        'getDeviceLocation',
      );
      final lat = raw?['latitude'];
      final lon = raw?['longitude'];
      if (lat is num && lon is num) {
        return (lat: lat.toDouble(), lon: lon.toDouble());
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> requestLocationPermission() async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>(
            'requestLocationPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<DeviceMediaState> getNowPlaying() async {
    if (!isAndroid) return const DeviceMediaState();
    try {
      final raw = await _dataChannel.invokeMethod<Map<Object?, Object?>>(
        'getNowPlaying',
      );
      if (raw == null) return const DeviceMediaState();
      return DeviceMediaState.fromMap(raw);
    } catch (_) {
      return const DeviceMediaState();
    }
  }

  static Future<bool> sendMediaKey(String command) async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>('sendMediaKey', {
            'command': command,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openNotificationAccessSettings() async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>(
            'openNotificationAccessSettings',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<DeviceCalendarEvent?> getNextCalendarEvent() async {
    if (!isAndroid) return null;
    try {
      final raw = await _dataChannel.invokeMethod<Map<Object?, Object?>>(
        'getNextCalendarEvent',
      );
      if (raw == null) return null;
      final title = raw['title'] is String ? raw['title'] as String : '';
      final startMs = raw['startMs'] is num
          ? (raw['startMs'] as num).toInt()
          : 0;
      if (title.isEmpty || startMs <= 0) return null;
      return DeviceCalendarEvent(
        title: title,
        start: DateTime.fromMillisecondsSinceEpoch(startMs),
        allDay: raw['allDay'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<bool> requestCalendarPermission() async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>(
            'requestCalendarPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<int?> getDeviceSteps() async {
    if (!isAndroid) return null;
    try {
      return await _dataChannel.invokeMethod<int>('getDeviceSteps');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> requestActivityPermission() async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>(
            'requestActivityPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<DeviceSystemToggles> getSystemToggles() async {
    if (!isAndroid) return const DeviceSystemToggles();
    try {
      final raw = await _dataChannel.invokeMethod<Map<Object?, Object?>>(
        'getSystemToggles',
      );
      if (raw == null) return const DeviceSystemToggles();
      return DeviceSystemToggles(
        wifi: raw['wifi'] is bool ? raw['wifi'] as bool : null,
        data: raw['data'] is bool ? raw['data'] as bool : null,
        location: raw['location'] is bool ? raw['location'] as bool : null,
        torch: raw['torch'] == true,
      );
    } catch (_) {
      return const DeviceSystemToggles();
    }
  }

  static Future<bool> toggleTorch(bool on) async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>('toggleTorch', {'on': on}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openSystemSettings(String panel) async {
    if (!isAndroid) return false;
    try {
      return await _dataChannel.invokeMethod<bool>('openSystemSettings', {
            'panel': panel,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> launchApp(String packageName) async {
    if (!isAndroid || packageName.trim().isEmpty) return false;
    try {
      return await _actionsChannel.invokeMethod<bool>('launchApp', {
            'packageName': packageName.trim(),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<({String name, String phone})?> pickContact() async {
    if (!isAndroid) return null;
    try {
      final raw = await _actionsChannel.invokeMethod<Map<Object?, Object?>>(
        'pickContact',
      );
      final name = raw?['name'];
      final phone = raw?['phone'];
      if (name is String && phone is String) {
        return (name: name, phone: phone);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

final deviceMediaProvider = FutureProvider<DeviceMediaState>(
  (ref) => DeviceDataBridge.getNowPlaying(),
);

final deviceCalendarEventProvider = FutureProvider<DeviceCalendarEvent?>(
  (ref) => DeviceDataBridge.getNextCalendarEvent(),
);

final deviceSystemTogglesProvider = FutureProvider<DeviceSystemToggles>(
  (ref) => DeviceDataBridge.getSystemToggles(),
);

final deviceStepsProvider = FutureProvider<int?>(
  (ref) => DeviceDataBridge.getDeviceSteps(),
);
