import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'device_info.dart';
import 'device_info_platform.dart';

/// Overridable in tests with a fake service.
final deviceInfoServiceProvider = Provider<DeviceInfoService>(
  (ref) => const PlatformDeviceInfoService(),
);

/// Current device info. autoDispose so it re-reads when a face or
/// the editor shows it again; faces also invalidate it on a timer
/// and on app resume while visible.
final deviceInfoProvider = FutureProvider.autoDispose<DeviceInfo>(
  (ref) => ref.watch(deviceInfoServiceProvider).fetch(),
);
