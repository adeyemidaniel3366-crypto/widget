import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'device_info.dart';

/// Android: asks MainActivity over a MethodChannel for battery
/// (BatteryManager), storage (StatFs) and Build.* identity fields.
/// None of these need a runtime permission. Other dart:io
/// platforms (desktop) report unavailable.
class PlatformDeviceInfoService implements DeviceInfoService {
  const PlatformDeviceInfoService({
    this.channel = const MethodChannel('material0/device_info'),
    this.debugForceAndroid = false,
  });

  final MethodChannel channel;

  /// Lets tests exercise the channel on a non-Android host.
  final bool debugForceAndroid;

  @override
  Future<DeviceInfo> fetch() async {
    if (!Platform.isAndroid && !debugForceAndroid) {
      return DeviceInfo.unavailable;
    }
    try {
      final map = await channel.invokeMapMethod<Object?, Object?>(
        'getDeviceInfo',
      );
      if (map == null) return DeviceInfo.unavailable;
      return DeviceInfo.fromMap(map);
    } on MissingPluginException {
      return DeviceInfo.unavailable;
    } on PlatformException {
      return DeviceInfo.unavailable;
    }
  }
}
