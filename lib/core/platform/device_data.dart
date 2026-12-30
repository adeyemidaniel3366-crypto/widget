import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

class DeviceMediaState {
  const DeviceMediaState({
    this.hasAccess = false,
    this.hasSession = false,
    this.title = '',
    this.artist = '',
    this.app = '',
    this.playing = false,
    this.durationSeconds = 0,
    this.positionSeconds = 0,
  });

  final bool hasAccess;
  final bool hasSession;
  final String title;
  final String artist;

  /// Name of the app that is playing, e.g. the music player.
  final String app;
  final bool playing;
  final int durationSeconds;
  final int positionSeconds;

  factory DeviceMediaState.fromMap(Map<Object?, Object?> map) =>
      DeviceMediaState(
        hasAccess: map['hasAccess'] == true,
        hasSession: map['hasSession'] == true,
        title: map['title'] is String ? map['title'] as String : '',
        artist: map['artist'] is String ? map['artist'] as String : '',
        app: map['app'] is String ? map['app'] as String : '',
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

/// A web browser on the phone, or the Google app.
class WebBrowser {
  const WebBrowser({
    required this.label,
    required this.packageName,
    this.isDefault = false,
  });
  final String label;
  final String packageName;

  /// The one Android opens links in.
  final bool isDefault;
}

class DeviceCalendarEvent {
  const DeviceCalendarEvent({
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
  });
  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;

  static DeviceCalendarEvent? fromMap(Map<Object?, Object?> map) {
    final startMs = map['startMs'];
    if (startMs is! num || startMs <= 0) return null;
    final endMs = map['endMs'] is num ? map['endMs'] as num : startMs;
    final allDay = map['allDay'] == true;
    // Android stores all-day events as UTC midnights; read as local
    // instants they would land on the wrong day west of Greenwich.
    DateTime at(num ms) {
      if (!allDay) return DateTime.fromMillisecondsSinceEpoch(ms.toInt());
      final utc = DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true);
      return DateTime(utc.year, utc.month, utc.day);
    }

    final title = map['title'] is String ? map['title'] as String : '';
    return DeviceCalendarEvent(
      title: title.isEmpty ? 'Untitled event' : title,
      start: at(startMs),
      end: at(endMs),
      allDay: allDay,
    );
  }
}

/// Access the user grants from the widget that needs it.
enum DeviceAccess { calendar, location, activity, media }

class DeviceSystemToggles {
  const DeviceSystemToggles({
    this.wifi,
    this.data,
    this.bluetooth,
    this.location,
    this.torch = false,
  });
  final bool? wifi;
  final bool? data;
  final bool? bluetooth;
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

  static Future<T?> _data<T>(String method, [Object? args]) =>
      _call<T>(_dataChannel, method, args);

  /// Every failure (no plugin, denied, platform error) reads as "no
  /// data", so faces show their connect/unavailable state.
  static Future<T?> _call<T>(
    MethodChannel channel,
    String method, [
    Object? args,
  ]) async {
    if (!isAndroid) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } catch (_) {
      return null;
    }
  }

  static List<InstalledApp> _apps(List<Object?>? raw) => [
    for (final item in raw ?? const [])
      if (item is Map &&
          item['label'] is String &&
          item['packageName'] is String)
        InstalledApp(
          label: item['label'] as String,
          packageName: item['packageName'] as String,
        ),
  ];

  static Future<List<InstalledApp>> getInstalledApps() async =>
      _apps(await _data<List<Object?>>('getInstalledApps'));

  /// The phone's own dialler, messages, browser and camera.
  static Future<List<InstalledApp>> getDefaultApps() async =>
      _apps(await _data<List<Object?>>('getDefaultApps'));

  static Future<Uint8List?> getAppIcon(String packageName) =>
      _data<Uint8List>('getAppIcon', {'packageName': packageName});

  static Future<Set<DeviceAccess>> getAccess() async {
    final raw = await _data<Map<Object?, Object?>>('getPermissionStatus');
    return {
      for (final a in DeviceAccess.values)
        if (raw?[a.name] == true) a,
    };
  }

  static Future<Map<String, int>> getZoneOffsets(List<String> zones) async {
    final raw = await _data<Map<Object?, Object?>>('getZoneOffsets', {
      'zones': zones,
    });
    return {
      for (final e in (raw ?? const {}).entries)
        if (e.key is String && e.value is num)
          e.key! as String: (e.value! as num).toInt(),
    };
  }

  /// Shows the phone's wallpaper behind the app window. Returns what
  /// the phone supports, or null where there is no real wallpaper.
  static Future<({bool blur, Color wallpaper})?> setBackdrop({
    required bool enabled,
    double blur = 0,
  }) async {
    final raw = await _data<Map<Object?, Object?>>('setBackdrop', {
      'enabled': enabled,
      'blur': blur,
    });
    if (raw?['wallpaper'] != true) return null;
    final color = raw?['wallpaperColor'];
    return (
      blur: raw?['blur'] == true,
      // Unknown wallpapers count as white, the hardest to read on.
      wallpaper: Color(color is int ? color : 0xFFFFFFFF),
    );
  }

  /// Searches [engine] in [browser] (empty: the default browser), as the
  /// Search Bar on the home screen does.
  static Future<bool> webSearch(
    String query, {
    String engine = 'google',
    String browser = '',
  }) async =>
      await _call<bool>(_actionsChannel, 'webSearch', {
        'query': query,
        'engine': engine,
        'browser': browser,
      }) ??
      false;

  /// Opens the Search Bar's box, listening.
  static Future<bool> openVoiceSearch() async =>
      await _call<bool>(_actionsChannel, 'openVoiceSearch') ?? false;

  /// The phone's browsers, its default first, then the Google app.
  static Future<List<WebBrowser>> getBrowsers() async => [
    for (final item in await _data<List<Object?>>('getBrowsers') ?? const [])
      if (item is Map &&
          item['label'] is String &&
          item['packageName'] is String)
        WebBrowser(
          label: item['label'] as String,
          packageName: item['packageName'] as String,
          isDefault: item['default'] == true,
        ),
  ];

  /// Whether the phone can turn speech into a search. True off Android,
  /// so the web preview shows the whole design.
  static Future<bool> canVoiceSearch() async =>
      !isAndroid || (await _data<bool>('canVoiceSearch') ?? false);

  static Future<bool> openMusicApp() async =>
      await _call<bool>(_actionsChannel, 'openMusicApp') ?? false;

  static Future<bool> openAppSettings() async =>
      await _call<bool>(_actionsChannel, 'openAppSettings') ?? false;

  static Future<Uint8List?> getNowPlayingArt() =>
      _data<Uint8List>('getNowPlayingArt');

  static Future<String?> getPlaceName(double lat, double lon) =>
      _data<String>('getPlaceName', {'latitude': lat, 'longitude': lon});

  static Future<({double lat, double lon})?> getDeviceLocation() async {
    if (!isAndroid) return null;
    try {
      final raw = await _dataChannel.invokeMethod<Map<Object?, Object?>>(
        'getDeviceLocation',
      );
      final lat = raw?['latitude'];
      final lon = raw?['longitude'];
      if (lat is num && lon is num && lat.isFinite && lon.isFinite) {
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

  /// Events from the phone's calendars, soonest first; null when the
  /// calendar cannot be read.
  static Future<List<DeviceCalendarEvent>?> getCalendarEvents(
    DateTime start,
    DateTime end,
  ) async {
    final raw = await _data<List<Object?>>('getCalendarEvents', {
      'startMs': start.millisecondsSinceEpoch,
      'endMs': end.millisecondsSinceEpoch,
    });
    if (raw == null) return null;
    return [
      for (final item in raw)
        if (item is Map) ?DeviceCalendarEvent.fromMap(item),
    ];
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
        bluetooth: raw['bluetooth'] is bool ? raw['bluetooth'] as bool : null,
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
