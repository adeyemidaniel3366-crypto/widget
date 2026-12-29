import 'device_info.dart';

/// Fallback for platforms with no device-info source.
class PlatformDeviceInfoService implements DeviceInfoService {
  const PlatformDeviceInfoService();

  @override
  Future<DeviceInfo> fetch() async => DeviceInfo.unavailable;
}
