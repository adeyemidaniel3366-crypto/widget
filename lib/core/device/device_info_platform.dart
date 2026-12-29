// Platform implementation of device-info reading, selected at
// compile time: Android/desktop via dart:io + MethodChannel, web
// via the Battery API, anything else unavailable.
export 'device_info_platform_stub.dart'
    if (dart.library.io) 'device_info_platform_io.dart'
    if (dart.library.js_interop) 'device_info_platform_web.dart';
