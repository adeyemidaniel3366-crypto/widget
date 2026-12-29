import '../native_widgets/native_widget_bridge.dart';

export '../native_widgets/native_widget_bridge.dart'
    show NativeWidgetBridge, NativeWidgetTarget, nativeWidgetTarget;

/// Battery Ring bridge, kept as a typed shortcut over the generalized
/// [NativeWidgetBridge] so existing callers/imports keep working.
/// New native widgets should use `NativeWidgetBridge` directly.
class BatteryWidgetBridge extends NativeWidgetBridge {
  BatteryWidgetBridge()
    : super(nativeWidgetTarget('battery_ring')!);

  static const receiverName = 'BatteryRingWidgetReceiver';
  static const qualifiedReceiver =
      'com.example.widget.BatteryRingWidgetReceiver';
  static const configKey = 'battery_config';
}
