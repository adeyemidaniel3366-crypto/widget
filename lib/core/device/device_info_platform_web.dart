import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'device_info.dart';

/// Web: browsers cannot read the chip, model, Android version or
/// real device storage, and the storage estimate is a browser quota
/// rather than device storage — showing it as "Storage Free" would
/// be misleading. The Battery API (where supported, e.g. Chrome on
/// Android) gives a real level/charging state, so that is all the
/// web preview reports; everything else stays null and the UI
/// shows "—" with a note that device info lives in the Android app.
class PlatformDeviceInfoService implements DeviceInfoService {
  const PlatformDeviceInfoService();

  @override
  Future<DeviceInfo> fetch() async {
    try {
      final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
      if (navigator == null || !navigator.has('getBattery')) {
        return const DeviceInfo(source: DeviceInfoSource.web);
      }
      final battery = await navigator
          .callMethod<JSPromise<JSObject>>('getBattery'.toJS)
          .toDart;
      final level = battery.getProperty<JSNumber?>('level'.toJS)?.toDartDouble;
      final charging = battery.getProperty<JSBoolean?>('charging'.toJS);
      return DeviceInfo(
        source: DeviceInfoSource.web,
        batteryLevel: level == null
            ? null
            : (level * 100).round().clamp(0, 100),
        isCharging: charging?.toDart,
      );
    } catch (_) {
      // Battery API rejected or unavailable (permissions, browser).
      return const DeviceInfo(source: DeviceInfoSource.web);
    }
  }
}
