import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_storage.dart';
import '../core/theme/appearance.dart';
import '../core/weather/weather_service.dart';
import '../features/wallpapers/data/pixabay_source.dart';
import '../features/wallpapers/domain/wallpaper.dart';
import '../features/widgets/domain/widget_config.dart';

/// Overridden in main() with real instances / preloaded values.
final storageProvider = Provider<AppStorage>(
  (ref) => throw UnimplementedError('storageProvider must be overridden'),
);
final initialAppearanceProvider = Provider<AppearanceSettings>(
  (ref) => const AppearanceSettings(),
);
final initialOnboardedProvider = Provider<bool>((ref) => false);
final initialConfigsProvider = Provider<Map<String, WidgetConfig>>(
  (ref) => const {},
);
final initialMyWidgetsProvider = Provider<List<String>>((ref) => const []);
final initialFavouritesProvider = Provider<List<Map<String, Object?>>>(
  (ref) => const [],
);

/// Persistence is best-effort from the UI's point of view: state is
/// already updated in memory, and a failed write must not become an
/// unhandled async error. Failures are logged in debug builds.
void _persist(Future<void> write) {
  unawaited(
    write.catchError((Object e) {
      assert(() {
        // ignore: avoid_print
        print('Persist failed: $e');
        return true;
      }());
    }),
  );
}

final weatherServiceProvider = Provider<WeatherService>(
  (ref) => const UnavailableWeatherService(),
);

final wallpaperSourceProvider = Provider<WallpaperSource>(
  (ref) => PixabaySource(ref.watch(storageProvider)),
);

class AppearanceNotifier extends Notifier<AppearanceSettings> {
  @override
  AppearanceSettings build() => ref.watch(initialAppearanceProvider);

  void update(AppearanceSettings settings) {
    state = settings;
    _persist(ref.read(storageProvider).saveAppearance(settings));
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceSettings>(
      AppearanceNotifier.new,
    );

class OnboardedNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(initialOnboardedProvider);
  void complete() {
    state = true;
    _persist(ref.read(storageProvider).saveOnboarded(true));
  }
}

final onboardedProvider = NotifierProvider<OnboardedNotifier, bool>(
  OnboardedNotifier.new,
);

class WidgetConfigsNotifier extends Notifier<Map<String, WidgetConfig>> {
  @override
  Map<String, WidgetConfig> build() => ref.watch(initialConfigsProvider);

  WidgetConfig configFor(String widgetId) =>
      state[widgetId] ?? WidgetConfig(widgetId: widgetId);

  void save(WidgetConfig config) {
    state = {...state, config.widgetId: config};
    _persist(ref.read(storageProvider).saveWidgetConfig(config));
  }
}

final widgetConfigsProvider =
    NotifierProvider<WidgetConfigsNotifier, Map<String, WidgetConfig>>(
      WidgetConfigsNotifier.new,
    );

class MyWidgetsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.watch(initialMyWidgetsProvider);

  void add(String id) {
    if (state.contains(id)) return;
    state = [...state, id];
    _persist(ref.read(storageProvider).saveMyWidgetIds(state));
  }

  /// Re-insert at [index] (undo of a removal), clamped to bounds.
  void restore(int index, String id) {
    if (state.contains(id)) return;
    final next = [...state]..insert(index.clamp(0, state.length), id);
    state = next;
    _persist(ref.read(storageProvider).saveMyWidgetIds(state));
  }

  void remove(String id) {
    state = state.where((e) => e != id).toList();
    _persist(ref.read(storageProvider).saveMyWidgetIds(state));
  }
}

final myWidgetsProvider = NotifierProvider<MyWidgetsNotifier, List<String>>(
  MyWidgetsNotifier.new,
);

class FavouritesNotifier extends Notifier<List<Map<String, Object?>>> {
  @override
  List<Map<String, Object?>> build() => ref.watch(initialFavouritesProvider);

  bool isFavourite(String id) => state.any((f) => f['id'] == id);

  /// Stores attribution metadata only. Downloaded files (when the
  /// download flag is on) are stored on-device; Pixabay URLs are
  /// never persisted because they expire.
  void toggle(WallpaperItem item) {
    if (isFavourite(item.id)) {
      state = state.where((f) => f['id'] != item.id).toList();
    } else {
      state = [...state, item.toJson()];
    }
    _persist(ref.read(storageProvider).saveFavourites(state));
  }
}

final favouritesProvider =
    NotifierProvider<FavouritesNotifier, List<Map<String, Object?>>>(
      FavouritesNotifier.new,
    );
