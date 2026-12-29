import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:home_widget/home_widget.dart';

import '../widgets/domain/widget_config.dart';

/// Dart side of a native (Kotlin/Jetpack Glance) home-screen widget:
/// mirrors the editor config as a JSON snapshot the Glance widget
/// reads, asks it to redraw, and requests pinning where the launcher
/// supports it.
///
/// One descriptor per widget that has shipped natively. Adding a
/// widget is: add its entry here, flip `nativeReady` in the catalog,
/// and ship the Kotlin receiver (see ROADMAP.md "How to add a
/// native widget").
class NativeWidgetTarget {
  const NativeWidgetTarget({
    required this.widgetId,
    required this.receiverName,
    required this.qualifiedReceiver,
    required this.configKey,
  });

  /// Catalog id, e.g. `battery_ring`.
  final String widgetId;

  /// home_widget receiver name (class name without package).
  final String receiverName;

  /// Fully-qualified Android receiver class.
  final String qualifiedReceiver;

  /// SharedPreferences key the JSON config snapshot is stored under.
  final String configKey;
}

/// The native widgets that can actually be pinned today. Keep in
/// sync with `nativeReady` in `widget_catalog.dart` — a catalog test
/// enforces the match.
const Map<String, NativeWidgetTarget> kNativeWidgetTargets = {
  'battery_ring': NativeWidgetTarget(
    widgetId: 'battery_ring',
    receiverName: 'BatteryRingWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.BatteryRingWidgetReceiver',
    configKey: 'battery_config',
  ),
  'pinned_note': NativeWidgetTarget(
    widgetId: 'pinned_note',
    receiverName: 'PinnedNoteWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.PinnedNoteWidgetReceiver',
    configKey: 'pinned_note_config',
  ),
  'daily_quote': NativeWidgetTarget(
    widgetId: 'daily_quote',
    receiverName: 'DailyQuoteWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.DailyQuoteWidgetReceiver',
    configKey: 'daily_quote_config',
  ),
  'countdown': NativeWidgetTarget(
    widgetId: 'countdown',
    receiverName: 'CountdownWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.CountdownWidgetReceiver',
    configKey: 'countdown_config',
  ),
  'tasks': NativeWidgetTarget(
    widgetId: 'tasks',
    receiverName: 'TasksWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.TasksWidgetReceiver',
    configKey: 'tasks_config',
  ),
  'habit_streak': NativeWidgetTarget(
    widgetId: 'habit_streak',
    receiverName: 'HabitStreakWidgetReceiver',
    qualifiedReceiver: 'com.example.widget.HabitStreakWidgetReceiver',
    configKey: 'habit_streak_config',
  ),
};

/// The native target for [widgetId], or null while that widget is
/// preview-only (no Glance implementation yet).
NativeWidgetTarget? nativeWidgetTarget(String widgetId) =>
    kNativeWidgetTargets[widgetId];

class NativeWidgetBridge {
  NativeWidgetBridge(this.target);
  final NativeWidgetTarget target;

  Future<void> publishConfig(WidgetConfig config) async {
    // Home-screen widgets are Android-only; the web preview has no
    // native widget to update.
    if (kIsWeb) return;
    await HomeWidget.saveWidgetData<String>(target.configKey, config.encode());
    await HomeWidget.updateWidget(
      name: target.receiverName,
      qualifiedAndroidName: target.qualifiedReceiver,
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
        qualifiedAndroidName: target.qualifiedReceiver,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
