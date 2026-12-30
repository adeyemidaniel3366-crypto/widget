import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_storage.dart';
import '../core/theme/appearance.dart';
import '../core/weather/open_meteo_weather_service.dart';
import '../core/weather/weather_service.dart';
import '../features/native_widgets/native_widget_bridge.dart';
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
  (ref) => OpenMeteoWeatherService(ref.watch(storageProvider)),
);

final wallpaperSourceProvider = Provider<WallpaperSource>(
  (ref) => PixabaySource(ref.watch(storageProvider)),
);

class AppearanceNotifier extends Notifier<AppearanceSettings> {
  Timer? _restyle;

  @override
  AppearanceSettings build() {
    ref.onDispose(() => _restyle?.cancel());
    return ref.watch(initialAppearanceProvider);
  }

  void update(AppearanceSettings settings) {
    state = settings;
    _persist(ref.read(storageProvider).saveAppearance(settings));
    // Home-screen widgets that follow the app change with it. Wait for
    // a colour or slider drag to finish before redrawing them all.
    _restyle?.cancel();
    _restyle = Timer(const Duration(milliseconds: 500), () {
      unawaited(restyleNativeWidgets(ref.read(widgetConfigsProvider), state));
    });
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
  int _instanceCounter = 0;

  @override
  Map<String, WidgetConfig> build() => ref.watch(initialConfigsProvider);

  /// The saved widget (or a fresh one), looking like the app wherever
  /// the user has not chosen something else.
  WidgetConfig configFor(String id) => (state[id] ?? WidgetConfig(widgetId: id))
      .withApp(ref.read(appearanceProvider));

  void save(WidgetConfig config) {
    state = {...state, config.instanceId: config};
    _persist(ref.read(storageProvider).saveWidgetConfig(config));
    if (nativeWidgetTarget(config.widgetId) case final target?) {
      unawaited(
        NativeWidgetBridge(target)
            .publishIfShown(config.withApp(ref.read(appearanceProvider))),
      );
    }
  }

  /// Takes over what was ticked or counted on the home screen, so the
  /// app never shows, or writes back, something older.
  Future<void> syncFromHomeScreen() async {
    for (final (widgetId, instanceId, content)
        in await readHomeScreenChanges()) {
      if (!ref.mounted) return;
      final config =
          state[instanceId] ??
          WidgetConfig(widgetId: widgetId, instanceId: instanceId);
      save(config.copyWith(content: content));
    }
  }

  /// Creates a new independent instance of [source.widgetId] (or a fresh
  /// design id), persists it, and returns the new config.
  WidgetConfig duplicate(WidgetConfig source, {String? label}) {
    _instanceCounter++;
    final newId =
        '${source.widgetId}_${DateTime.now().millisecondsSinceEpoch}_$_instanceCounter';
    final copy = source.copyWith(
      instanceId: newId,
      label: label ?? '${source.label ?? source.widgetId} (copy)',
    );
    save(copy);
    return copy;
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

  /// Drag-to-reorder: move the item at [oldIndex] to [newIndex]
  /// (the index it should end up at, as `onReorderItem` reports).
  /// The new order is persisted immediately, like every other change
  /// to this list; instance ids (duplicates included) are untouched.
  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    final target = newIndex.clamp(0, state.length - 1);
    if (target == oldIndex) return;
    final next = [...state];
    next.insert(target, next.removeAt(oldIndex));
    state = next;
    _persist(ref.read(storageProvider).saveMyWidgetIds(state));
  }

  /// Move the item at [index] by [delta] places (menu/keyboard
  /// alternative to dragging), clamped to the ends of the list.
  void moveBy(int index, int delta) {
    if (index < 0 || index >= state.length) return;
    final target = (index + delta).clamp(0, state.length - 1);
    if (target == index) return;
    final next = [...state];
    next.insert(target, next.removeAt(index));
    state = next;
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

/// What the phone offers behind Translucent mode: null until asked, and
/// [real] false where there is no phone wallpaper (the web preview).
typedef BackdropSupport = ({bool real, bool blur, Color wallpaper});

class BackdropSupportNotifier extends Notifier<BackdropSupport?> {
  @override
  BackdropSupport? build() => null;
  void set(BackdropSupport support) => state = support;
}

final backdropSupportProvider =
    NotifierProvider<BackdropSupportNotifier, BackdropSupport?>(
      BackdropSupportNotifier.new,
    );

final favouritesProvider =
    NotifierProvider<FavouritesNotifier, List<Map<String, Object?>>>(
      FavouritesNotifier.new,
    );
