import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:home_widget/home_widget.dart';

import '../../core/platform/platform_actions.dart';
import '../../core/theme/appearance.dart';
import '../widgets/domain/widget_catalog.dart';
import '../widgets/domain/widget_config.dart';
import '../widgets/domain/widget_content.dart';

// The Dart side of the home-screen widgets (HomeSlots.kt).
//
// Android's widget list has three empty widgets, one per size. Each one
// placed is a slot with a number, and `slot_<number>` says which saved
// widget it shows. That widget's look and content are a JSON snapshot
// under `<instance id>_config`, which Kotlin draws and, when something
// is ticked or counted there, changes.

/// The Android widget of each size (class name without package).
const Map<String, String> kSizeReceivers = {
  '2x2': 'SmallWidgetReceiver',
  '4x2': 'WideWidgetReceiver',
  '4x4': 'LargeWidgetReceiver',
};

String _configKey(String instanceId) => '${instanceId}_config';

/// Every saved widget, and each design's first one with its defaults
/// until it is saved.
Iterable<WidgetConfig> _all(Map<String, WidgetConfig> configs) => {
  for (final design in kWidgetCatalog)
    design.id: WidgetConfig(widgetId: design.id),
  for (final config in configs.values)
    if (widgetById(config.widgetId).id == config.widgetId)
      config.instanceId: config,
}.values;

Future<void>? _bridgeActive;

Future<T> _serialized<T>(Future<T> Function() action) {
  final prev = _bridgeActive;
  final run = prev == null
      ? action()
      : prev.then((_) => action(), onError: (_) => action());
  final done = run.then((_) {}, onError: (_) {});
  _bridgeActive = done;
  unawaited(
    done.whenComplete(() {
      if (identical(_bridgeActive, done)) _bridgeActive = null;
    }),
  );
  return run;
}

/// Writes [config] for the home screen and redraws it wherever it is
/// shown. Does nothing where there is no home screen (web, tests).
Future<void> publishWidget(WidgetConfig config) {
  if (kIsWeb) return Future.value();
  return _serialized(() async {
    try {
      await _write(config.instanceId, _toJson(config));
      await _redraw();
    } catch (_) {
      // No home-screen widgets here (tests, desktop).
    }
  });
}

/// Makes the placed widget [slot] show [config]. False when it could
/// not be saved.
Future<bool> showInSlot(int slot, WidgetConfig config) {
  if (kIsWeb) return Future.value(false);
  return _serialized(() async {
    try {
      await _write(config.instanceId, _toJson(config));
      await HomeWidget.saveWidgetData<String>('slot_$slot', config.instanceId);
      await _redraw();
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// Asks the launcher for a new home-screen widget that shows [config],
/// in the size it is set to. False when the launcher cannot be asked.
Future<bool> pinWidget(WidgetConfig config) async {
  await publishWidget(config);
  return PlatformActions.pinWidget(
    size: config.size,
    instanceId: config.instanceId,
  );
}

/// Repaints every home-screen widget in the app's current look. Content
/// already there is kept: tasks and habits are ticked there, and the
/// app's copy is older.
Future<void> restyleNativeWidgets(
  Map<String, WidgetConfig> configs,
  AppearanceSettings app,
) {
  if (kIsWeb) return Future.value();
  return _serialized(() async {
    try {
      for (final config in _all(configs)) {
        final json = _toJson(config.withApp(app));
        if (await _read(config.instanceId)
            case {'content': final Map<Object?, Object?> content} &&
                final current) {
          json['content'] = {
            ...json['content']! as Map<String, Object?>,
            ...content.cast<String, Object?>(),
          };
          // Still to be read back by the app.
          if (current['touched'] == true) json['touched'] = true;
        }
        await _write(config.instanceId, json);
      }
      // Widgets nothing was chosen for yet look like the app too.
      await _write(
        'blank',
        const WidgetConfig(widgetId: 'blank').withApp(app).toNativeJson(),
      );
      await _redraw();
    } catch (_) {
      // No home-screen widgets here (tests, desktop).
    }
  });
}

/// What was ticked, counted or started on the home screen since the app
/// last looked: the saved widgets with their new content.
Future<List<WidgetConfig>> readHomeScreenChanges(
  Map<String, WidgetConfig> configs,
) {
  if (kIsWeb) return Future.value(const []);
  return _serialized(() async {
    try {
      return [
        for (final config in _all(configs))
          if (await _read(config.instanceId) case {
            'touched': true,
            'content': final Map<Object?, Object?> content,
          })
            config.copyWith(content: WidgetConfig.sanitiseContent(content)),
      ];
    } catch (_) {
      return const [];
    }
  });
}

/// Redraws the widgets, because what the phone tells them may have
/// changed: access was granted, or the app was away for a while.
Future<void> refreshPhoneWidgets() async {
  if (kIsWeb) return;
  try {
    await _redraw();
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

/// Defaults included, so an untouched widget matches its preview.
Map<String, Object?> _toJson(WidgetConfig config) => {
  ...config.toNativeJson(),
  'content': contentFor(config.widgetId, config.content),
};

Future<Map<String, Object?>?> _read(String instanceId) async {
  final raw = await HomeWidget.getWidgetData<String>(_configKey(instanceId));
  if (raw == null) return null;
  try {
    return (jsonDecode(raw) as Map).cast<String, Object?>();
  } catch (_) {
    return null; // A damaged snapshot is replaced whole.
  }
}

Future<void> _write(String instanceId, Map<String, Object?> json) =>
    HomeWidget.saveWidgetData<String>(_configKey(instanceId), jsonEncode(json));

Future<void> _redraw() async {
  for (final receiver in kSizeReceivers.values) {
    await HomeWidget.updateWidget(
      name: receiver,
      qualifiedAndroidName: 'com.example.widget.$receiver',
    );
  }
}
