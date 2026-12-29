import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:workmanager/workmanager.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/storage/app_storage.dart';
import 'features/battery/battery_bridge.dart';
import 'features/widgets/domain/widget_config.dart';

/// Background refresh entry point (WorkManager). Kept tiny and
/// battery-friendly: redraws the Battery Ring from fresh native state
/// via its config snapshot. Daily widgets (quote/countdown) will join
/// this task in their phases.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final storage = await SharedPrefsStorage.create();
      final configs = await storage.loadWidgetConfigs();
      final config =
          configs['battery_ring'] ??
          const WidgetConfig(widgetId: 'battery_ring');
      await BatteryWidgetBridge().publishConfig(config);
    } catch (_) {
      // Background work must never crash the host process.
    }
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsStorage.create();
  final appearance = await storage.loadAppearance();
  final onboarded = await storage.loadOnboarded();
  final configs = await storage.loadWidgetConfigs();
  final myWidgets = await storage.loadMyWidgetIds();
  final favourites = await storage.loadFavourites();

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
      ],
      child: const WidgetApp(),
    ),
  );
}
