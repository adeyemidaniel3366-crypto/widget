import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:home_widget/home_widget.dart';

import '../widgets/domain/widget_config.dart';

/// Dart side of the Battery Ring home-screen widget.
/// Mirrors the editor config as a JSON snapshot the Glance widget
/// reads, asks it to redraw, and requests pinning where the launcher
/// supports it.
class BatteryWidgetBridge {
  static const receiverName = 'BatteryRingWidgetReceiver';
  static const qualifiedReceiver =
      'com.example.widget.BatteryRingWidgetReceiver';
  static const configKey = 'battery_config';

  Future<void> publishConfig(WidgetConfig config) async {
    // Home-screen widgets are Android-only; the web preview has no
    // native widget to update.
    if (kIsWeb) return;
    await HomeWidget.saveWidgetData<String>(configKey, config.encode());
    await HomeWidget.updateWidget(
      name: receiverName,
      qualifiedAndroidName: qualifiedReceiver,
    );
  }

  /// Returns true if the pin request was shown. Launchers that don't
  /// support pinning return false/null — caller shows manual steps.
  Future<bool> requestPin() async {
    if (kIsWeb) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported();
      if (supported != true) return false;
      await HomeWidget.requestPinWidget(
        qualifiedAndroidName: qualifiedReceiver,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
