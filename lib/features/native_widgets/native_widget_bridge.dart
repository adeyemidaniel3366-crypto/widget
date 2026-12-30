import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:home_widget/home_widget.dart';

import '../../core/theme/appearance.dart';
import '../widgets/domain/widget_catalog.dart';
import '../widgets/domain/widget_config.dart';
import '../widgets/domain/widget_content.dart';

/// Dart side of a native (Kotlin/Jetpack Glance) home-screen widget:
/// mirrors the editor config as a JSON snapshot the Glance widget
/// reads, asks it to redraw, and requests pinning where the launcher
/// supports it.
///
/// Every design in the catalogue has one. The Kotlin receiver is named
/// after the design id (see ROADMAP.md "How to add a widget").
class NativeWidgetTarget {
  const NativeWidgetTarget({
    required this.widgetId,
    required this.receiverName,
    required this.configKey,
  });

  factory NativeWidgetTarget.of(String widgetId) => NativeWidgetTarget(
    widgetId: widgetId,
    receiverName:
        '${[for (final word in widgetId.split('_')) word[0].toUpperCase() + word.substring(1)].join()}'
        'WidgetReceiver',
    // Named before the ids were settled; renaming it would lose the
    // look of rings already on home screens.
    configKey: widgetId == 'battery_ring'
        ? 'battery_config'
        : '${widgetId}_config',
  );

  /// Catalog id, e.g. `battery_ring`.
  final String widgetId;

  /// home_widget receiver name (class name without package).
  final String receiverName;

  /// Fully-qualified Android receiver class.
  String get qualifiedReceiver => 'com.example.widget.$receiverName';

  /// SharedPreferences key the JSON config snapshot is stored under.
  final String configKey;
}

/// The home-screen target of every design, by catalogue id.
final Map<String, NativeWidgetTarget> kNativeWidgetTargets = {
  for (final design in kWidgetCatalog)
    design.id: NativeWidgetTarget.of(design.id),
};

/// The native target for [widgetId], or null when there is no such
/// design.
NativeWidgetTarget? nativeWidgetTarget(String widgetId) =>
    kNativeWidgetTargets[widgetId];

/// Repaints every home-screen widget in the app's current look.
Future<void> restyleNativeWidgets(
  Map<String, WidgetConfig> configs,
  AppearanceSettings app,
) async {
  if (kIsWeb) return;
  try {
    for (final target in kNativeWidgetTargets.values) {
      await NativeWidgetBridge(target).publishStyle(configs, app);
    }
  } catch (_) {
    // No home-screen widgets here (tests, desktop).
  }
}

/// What was ticked, counted or started on the home screen since the app
/// last looked: saved-widget id and its new content.
Future<List<(String widgetId, String instanceId, ContentMap content)>>
readHomeScreenChanges() async {
  if (kIsWeb) return const [];
  try {
    return [
      for (final target in kNativeWidgetTargets.values)
        if (await NativeWidgetBridge(target)._snapshot()
            case {
                  'touched': true,
                  'content': final Map<Object?, Object?> content,
                } &&
                final snapshot)
          (
            target.widgetId,
            _instanceOf(snapshot, target),
            WidgetConfig.sanitiseContent(content),
          ),
    ];
  } catch (_) {
    return const [];
  }
}

/// Redraws the widgets that show the phone's own data, after access was
/// granted or the app comes back from another one.
Future<void> refreshPhoneWidgets() async {
  if (kIsWeb) return;
  try {
    for (final id in const [
      'today_glance',
      'month_calendar',
      'agenda',
      'weather_now',
      'sun_moon',
      'now_playing',
      'steps_activity',
    ]) {
      await NativeWidgetBridge(nativeWidgetTarget(id)!)._redraw();
    }
  } catch (_) {
    // No home-screen widgets here (tests, desktop).
  }
}

/// Saves where the phone is, so widgets can fetch their weather while
/// the app is closed. Kept on the phone, to about 1 km.
Future<void> saveHomePlace(double lat, double lon, String? name) async {
  if (kIsWeb) return;
  final place = jsonEncode({
    'lat': double.parse(lat.toStringAsFixed(2)),
    'lon': double.parse(lon.toStringAsFixed(2)),
    'name': name ?? '',
  });
  try {
    if (await HomeWidget.getWidgetData<String>('home_place') == place) return;
    await HomeWidget.saveWidgetData<String>('home_place', place);
    // The forecast on file is for somewhere else.
    await HomeWidget.saveWidgetData<String>('weather_data_', null);
    await refreshPhoneWidgets();
  } catch (_) {
    // No home-screen widgets here (tests, desktop).
  }
}

String _instanceOf(Map<String, Object?> snapshot, NativeWidgetTarget target) =>
    switch (snapshot['instanceId']) {
      final String id => id,
      _ => target.widgetId,
    };

class NativeWidgetBridge {
  NativeWidgetBridge(this.target);
  final NativeWidgetTarget target;

  /// Puts [config] on the home screen, whatever is there now.
  Future<void> publishConfig(WidgetConfig config) async {
    // Home-screen widgets are Android-only; the web preview has no
    // native widget to update.
    if (kIsWeb) return;
    await _publish(_toJson(config));
  }

  /// Updates the home screen when it is [config] that is shown there.
  /// Android widgets share one snapshot per design, so saving a copy
  /// must not replace the one the user placed.
  Future<void> publishIfShown(WidgetConfig config) async {
    if (kIsWeb) return;
    try {
      final current = await _snapshot();
      final shown = current == null
          ? target.widgetId
          : _instanceOf(current, target);
      if (shown == config.instanceId) await publishConfig(config);
    } catch (_) {
      // No home-screen widgets here (tests, desktop).
    }
  }

  /// Updates the look but keeps the content already on the home screen:
  /// tasks and habits are ticked there, and the app's copy is older.
  Future<void> publishStyle(
    Map<String, WidgetConfig> configs,
    AppearanceSettings app,
  ) async {
    if (kIsWeb) return;
    final current = await _snapshot();
    final shown = current == null ? null : _instanceOf(current, target);
    final config =
        configs[shown] ??
        configs[target.widgetId] ??
        WidgetConfig(widgetId: target.widgetId);
    final json = _toJson(config.withApp(app));
    if (current case {'content': final Map<Object?, Object?> content}
        when config.instanceId == shown) {
      json['content'] = {
        ...json['content']! as Map<String, Object?>,
        ...content.cast<String, Object?>(),
      };
      // Still to be read back by the app.
      if (current['touched'] == true) json['touched'] = true;
    }
    await _publish(json);
  }

  /// Defaults included, so an untouched widget matches its preview.
  Map<String, Object?> _toJson(WidgetConfig config) => {
    ...config.toNativeJson(),
    'content': contentFor(target.widgetId, config.content),
  };

  Future<Map<String, Object?>?> _snapshot() async {
    final raw = await HomeWidget.getWidgetData<String>(target.configKey);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null; // A damaged snapshot is replaced whole.
    }
  }

  Future<void> _publish(Map<String, Object?> json) async {
    await HomeWidget.saveWidgetData<String>(target.configKey, jsonEncode(json));
    await _redraw();
  }

  Future<void> _redraw() => HomeWidget.updateWidget(
    name: target.receiverName,
    qualifiedAndroidName: target.qualifiedReceiver,
  );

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
