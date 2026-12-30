import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:workmanager/workmanager.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/storage/app_storage.dart';
import 'features/native_widgets/native_widget_bridge.dart';

/// Background refresh entry point (WorkManager). Kept tiny and
/// battery-friendly: redraws every native-ready widget so dates, the
/// battery level and the app's look are fresh. Content on the home
/// screen is left alone.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final storage = await SharedPrefsStorage.create();
      await restyleNativeWidgets(
        await storage.loadWidgetConfigs(),
        await storage.loadAppearance(),
      );
    } catch (_) {
      // Background work must never crash the host process.
    }
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Friendly fallback instead of the red error screen if a widget
  // (e.g. a face with damaged saved content) throws while building.
  ErrorWidget.builder = (details) => Material(
    color: const Color(0xFF1C1B19),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white70, size: 36),
            const SizedBox(height: 12),
            Text(
              'Something could not be displayed. '
              'Restarting the app usually fixes it; your saved '
              'widgets are kept on this device.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    ),
  );
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  final storage = await SharedPrefsStorage.create();
  final (
    appearance,
    onboarded,
    configs,
    myWidgets,
    favourites,
    pixabayKey,
  ) = await (
    storage.loadAppearance(),
    storage.loadOnboarded(),
    storage.loadWidgetConfigs(),
    storage.loadMyWidgetIds(),
    storage.loadFavourites(),
    storage.loadPixabayKey(),
  ).wait;

  // WorkManager is Android/iOS-only; the web preview skips it.
  if (!kIsWeb) {
    try {
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask(
        'widget-daily-refresh',
        'widgetDailyRefresh',
        frequency: const Duration(hours: 12),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (_) {
      // WorkManager is unavailable on some platforms/test hosts; the app
      // and widgets still work with system-scheduled updates.
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        initialAppearanceProvider.overrideWithValue(appearance),
        initialOnboardedProvider.overrideWithValue(onboarded),
        initialConfigsProvider.overrideWithValue(configs),
        initialMyWidgetsProvider.overrideWithValue(myWidgets),
        initialFavouritesProvider.overrideWithValue(favourites),
        initialPixabayKeyProvider.overrideWithValue(pixabayKey),
      ],
      child: const WidgetApp(),
    ),
  );
  // Widgets already placed pick up changes made by an app update.
  unawaited(restyleNativeWidgets(configs, appearance));
}
