/// Real information read from the device the app is running on:
/// battery, storage, model, Android version and chip.
///
/// These values are never user-entered. On Android they come from a
/// platform channel (BatteryManager, StatFs, Build.*); on the web
/// only the Battery API is available, so the other fields stay null
/// and the UI shows an honest unavailable state instead of inventing
/// numbers.
enum DeviceInfoSource { android, web, unavailable }

class DeviceInfo {
  const DeviceInfo({
    this.source = DeviceInfoSource.unavailable,
    this.batteryLevel,
    this.isCharging,
    this.chargeTimeRemainingMinutes,
    this.storageFreeBytes,
    this.storageTotalBytes,
    this.deviceModel,
    this.manufacturer,
    this.androidVersion,
    this.sdkInt,
    this.chip,
  });

  static const unavailable = DeviceInfo();

  final DeviceInfoSource source;

  /// 0–100, or null when the platform cannot report it.
  final int? batteryLevel;
  final bool? isCharging;

  /// Android BatteryManager estimate; null when unknown/not charging.
  final int? chargeTimeRemainingMinutes;

  final int? storageFreeBytes;
  final int? storageTotalBytes;

  /// e.g. "NOTE Edge" (Build.MODEL).
  final String? deviceModel;
  final String? manufacturer;

  /// e.g. "16" (Build.VERSION.RELEASE).
  final String? androidVersion;
  final int? sdkInt;

  /// e.g. "MT6858V/ZA" (Build.SOC_MODEL, falling back to HARDWARE).
  final String? chip;

  bool get hasBattery => batteryLevel != null;
  bool get hasStorage =>
      storageFreeBytes != null &&
      storageTotalBytes != null &&
      storageTotalBytes! > 0;

  /// Free/total in 0–1 for the storage bar; 0 when unknown.
  double get storageFreeFraction =>
      hasStorage ? (storageFreeBytes! / storageTotalBytes!).clamp(0.0, 1.0) : 0;

  /// "34.01G" — decimal gigabytes, two places, as in the dashboard.
  String get storageFreeLabel =>
      storageFreeBytes == null ? '—' : formatGigabytes(storageFreeBytes!);

  String get batteryLabel => batteryLevel == null ? '—%' : '$batteryLevel%';

  String get androidLabel =>
      androidVersion == null ? '—' : 'Android $androidVersion';

  String get deviceLabel {
    final model = deviceModel?.trim() ?? '';
    return model.isEmpty ? '—' : model;
  }

  String get chipLabel {
    final value = chip?.trim() ?? '';
    return value.isEmpty ? '—' : value;
  }

  /// Tolerant parsing of the platform-channel map: wrong-typed or
  /// missing fields degrade to null instead of throwing.
  factory DeviceInfo.fromMap(Map<Object?, Object?> map) {
    int? asInt(Object? v) => v is num && v.isFinite ? v.toInt() : null;
    String? asString(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    int? asNonNegInt(Object? v) {
      final n = asInt(v);
      return n != null && n >= 0 ? n : null;
    }

    final level = asInt(map['batteryLevel']);
    return DeviceInfo(
      source: DeviceInfoSource.android,
      batteryLevel: level?.clamp(0, 100),
      isCharging: map['isCharging'] is bool ? map['isCharging'] as bool : null,
      chargeTimeRemainingMinutes: asInt(map['chargeTimeRemainingMinutes']),
      storageFreeBytes: asNonNegInt(map['storageFreeBytes']),
      storageTotalBytes: asNonNegInt(map['storageTotalBytes']),
      deviceModel: asString(map['deviceModel']),
      manufacturer: asString(map['manufacturer']),
      androidVersion: asString(map['androidVersion']),
      sdkInt: asInt(map['sdkInt']),
      chip: asString(map['chip']),
    );
  }
}

/// Bytes → "34.01G" (decimal GB, matching how storage is marketed
/// and how Android reports it in Settings).
String formatGigabytes(int bytes) =>
    '${(bytes / 1000000000).toStringAsFixed(2)}G';

/// Reads [DeviceInfo] from the current platform.
abstract interface class DeviceInfoService {
  Future<DeviceInfo> fetch();
}
