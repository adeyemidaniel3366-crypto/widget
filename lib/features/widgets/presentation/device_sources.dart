import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/platform/device_data.dart';
import '../../../core/weather/open_meteo_weather_service.dart';
import '../../native_widgets/native_widget_bridge.dart';
import '../domain/widget_content.dart';

/// Live sources behind the widgets that show device information.
/// Each is empty/null until the phone can answer, so a face shows its
/// connect state instead of made-up values.

final deviceAccessProvider = FutureProvider<Set<DeviceAccess>>(
  (ref) => DeviceDataBridge.getAccess(),
);

final deviceMediaProvider = FutureProvider<DeviceMediaState>(
  (ref) => DeviceDataBridge.getNowPlaying(),
);

/// Artwork, keyed by track so it is only fetched when the song changes.
final deviceMediaArtProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, track) async {
      // Players publish the title a moment before the new cover.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return DeviceDataBridge.getNowPlayingArt();
    });

/// This month's events plus the week after it.
final deviceCalendarProvider = FutureProvider<List<DeviceCalendarEvent>?>((
  ref,
) {
  final now = DateTime.now();
  return DeviceDataBridge.getCalendarEvents(
    DateTime(now.year, now.month),
    // The whole month, and the two weeks Agenda looks ahead.
    DateTime(now.year, now.month + 1, 15),
  );
});

final deviceSystemTogglesProvider = FutureProvider<DeviceSystemToggles>(
  (ref) => DeviceDataBridge.getSystemToggles(),
);

/// Steps since midnight; null when the phone cannot count them.
final deviceStepsProvider = FutureProvider<int?>(
  (ref) => DeviceDataBridge.getDeviceSteps(),
);

final installedAppsProvider = FutureProvider<List<InstalledApp>>(
  (ref) => DeviceDataBridge.getInstalledApps(),
);

final browsersProvider = FutureProvider<List<WebBrowser>>(
  (ref) => DeviceDataBridge.getBrowsers(),
);

final canVoiceSearchProvider = FutureProvider<bool>(
  (ref) => DeviceDataBridge.canVoiceSearch(),
);

final defaultAppsProvider = FutureProvider<List<InstalledApp>>(
  (ref) => DeviceDataBridge.getDefaultApps(),
);

final appIconProvider = FutureProvider.family<Uint8List?, String>(
  (ref, packageName) => DeviceDataBridge.getAppIcon(packageName),
);

final zoneOffsetsProvider = FutureProvider<Map<String, int>>(
  (ref) => DeviceDataBridge.getZoneOffsets(kCityZones.values.toList()),
);

typedef DevicePlace = ({double lat, double lon, String? name});

final deviceLocationProvider = FutureProvider<DevicePlace?>((ref) async {
  final access = await ref.watch(deviceAccessProvider.future);
  if (!access.contains(DeviceAccess.location)) return null;
  final loc = await DeviceDataBridge.getDeviceLocation();
  if (loc == null) return null;
  final name = await DeviceDataBridge.getPlaceName(loc.lat, loc.lon);
  unawaited(saveHomePlace(loc.lat, loc.lon, name));
  return (lat: loc.lat, lon: loc.lon, name: name);
});

/// Live weather for a named place, or for this phone when it is ''.
final weatherProvider = FutureProvider.family<DetailedWeatherReading?, String>((
  ref,
  place,
) async {
  final here = place.isEmpty
      ? await ref.watch(deviceLocationProvider.future)
      : null;
  if (place.isEmpty && here == null) return null;
  final service = ref.read(weatherServiceProvider);
  if (service is! OpenMeteoWeatherService) return null;
  if (here == null) return service.fetchDetailed(city: place);
  // About 1 km precision: enough for weather, no more than is needed.
  return service.fetchByCoordinates(
    double.parse(here.lat.toStringAsFixed(2)),
    double.parse(here.lon.toStringAsFixed(2)),
    placeName: here.name,
  );
});

/// Asks for [access], then refreshes everything that depends on it.
/// Says plainly what to do when it was refused or does not exist here.
Future<void> connectDevice(
  BuildContext context,
  WidgetRef ref,
  DeviceAccess access,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text, {SnackBarAction? action}) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), action: action, persist: false),
    );

  if (!DeviceDataBridge.isAndroid) {
    say('This reads from your phone. Open the Android app to connect it.');
    return;
  }
  if (access == DeviceAccess.media) {
    // A settings page, not a dialog: the face refreshes on return.
    final opened = await DeviceDataBridge.openNotificationAccessSettings();
    say(
      opened
          ? 'Turn on Material 0 in the list, then come back.'
          : 'Could not open notification access settings.',
    );
    return;
  }
  final granted = await switch (access) {
    DeviceAccess.calendar => DeviceDataBridge.requestCalendarPermission(),
    DeviceAccess.location => DeviceDataBridge.requestLocationPermission(),
    _ => DeviceDataBridge.requestActivityPermission(),
  };
  if (!granted) {
    // Android stops showing the dialog after two refusals.
    say(
      'Permission is off, so this widget has nothing to show.',
      action: SnackBarAction(
        label: 'App settings',
        onPressed: () => unawaited(DeviceDataBridge.openAppSettings()),
      ),
    );
    return;
  }
  if (!context.mounted) return;
  ref.invalidate(deviceAccessProvider);
  switch (access) {
    case DeviceAccess.calendar:
      ref.invalidate(deviceCalendarProvider);
    case DeviceAccess.activity:
      ref.invalidate(deviceStepsProvider);
    case DeviceAccess.location || DeviceAccess.media:
      break; // Location follows the access provider.
  }
  unawaited(refreshPhoneWidgets());
}

/// An installed app's real launcher icon.
class AppIconImage extends ConsumerWidget {
  const AppIconImage(this.app, {super.key, this.size = 48});
  final InstalledApp app;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(appIconProvider(app.packageName)).value;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        width: size,
        height: size,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        app.label.isEmpty ? '?' : app.label.characters.first.toUpperCase(),
        style: TextStyle(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}
