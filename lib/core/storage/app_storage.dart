import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/widgets/domain/widget_config.dart';
import '../theme/appearance.dart';

/// Local persistence behind an interface. Phase 2 uses
/// SharedPreferences; drift is the planned database (DESIGN_RESEARCH.md
/// §2) and will replace this implementation without touching callers.
/// Favourites store metadata + local file paths, never Pixabay URLs.
abstract interface class AppStorage {
  Future<AppearanceSettings> loadAppearance();
  Future<void> saveAppearance(AppearanceSettings settings);
  Future<bool> loadOnboarded();
  Future<void> saveOnboarded(bool value);
  Future<Map<String, WidgetConfig>> loadWidgetConfigs();
  Future<void> saveWidgetConfig(WidgetConfig config);
  Future<List<String>> loadMyWidgetIds();
  Future<void> saveMyWidgetIds(List<String> ids);
  Future<List<Map<String, Object?>>> loadFavourites();
  Future<void> saveFavourites(List<Map<String, Object?>> favourites);

  Future<String?> readCache(String key);
  Future<void> writeCache(String key, String value);
  Future<void> clearCache();
}

class SharedPrefsStorage implements AppStorage {
  SharedPrefsStorage(this._prefs);
  final SharedPreferences _prefs;

  static Future<SharedPrefsStorage> create() async {
    final storage = SharedPrefsStorage(await SharedPreferences.getInstance());
    await storage._migrateIfNeeded();
    // Typed in by users of builds that had no key of their own.
    await storage._prefs.remove('pixabay_key');
    return storage;
  }

  static const _kAppearance = 'appearance';
  static const _kOnboarded = 'onboarded';
  static const _kConfigs = 'widget_configs';
  static const _kMyWidgets = 'my_widgets';
  static const _kFavourites = 'favourites';
  static const _cachePrefix = 'cache_';

  /// Storage schema version. v1 = unversioned keys (pre-1.1 saves);
  /// v2 adds this marker and per-entry corruption tolerance;
  /// v3 adds multi-instance keying (`instanceId`);
  /// v4 stores accent and opacity only when the user chose them.
  static const schemaVersion = 4;
  static const _kSchema = 'schema_version';

  Future<void> _migrateIfNeeded() async {
    final v = _prefs.getInt(_kSchema) ?? 1;
    if (v >= schemaVersion) return;
    // v1 -> v2: shapes are unchanged; readers now tolerate corrupt
    // entries individually. Nothing to rewrite.
    if (v < 4) await _dropUntouchedDefaults();
    await _prefs.setInt(_kSchema, schemaVersion);
  }

  /// Saves before v4 wrote every value, chosen or not. Values still at
  /// the old default are dropped so they follow the app; a translucent
  /// opacity the user did move is converted to what it looked like,
  /// because the slider used to be scaled down.
  Future<void> _dropUntouchedDefaults() async {
    Object? read(String key) {
      try {
        return jsonDecode(_prefs.getString(key) ?? 'null');
      } catch (_) {
        return null;
      }
    }

    final appearance = read(_kAppearance);
    if (appearance is Map && appearance['opacity'] == 0.72) {
      appearance.remove('opacity');
      await _prefs.setString(_kAppearance, jsonEncode(appearance));
    }
    final configs = read(_kConfigs);
    if (configs is! Map) return;
    for (final config in configs.values) {
      if (config is! Map) continue;
      if (config['accent'] == 0xFFF0A202) config.remove('accent');
      final opacity = config['opacity'];
      if (opacity is! num) continue;
      if (opacity >= 1) {
        config.remove('opacity');
      } else if (config['mode'] == AppearanceMode.translucent.name) {
        config['opacity'] = (opacity * 0.58).clamp(0.3, 0.74);
      }
    }
    await _prefs.setString(_kConfigs, jsonEncode(configs));
  }

  @override
  Future<AppearanceSettings> loadAppearance() async {
    final raw = _prefs.getString(_kAppearance);
    if (raw == null) return const AppearanceSettings();
    try {
      return AppearanceSettings.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return const AppearanceSettings();
    }
  }

  @override
  Future<void> saveAppearance(AppearanceSettings s) =>
      _prefs.setString(_kAppearance, jsonEncode(s.toJson()));

  @override
  Future<bool> loadOnboarded() async {
    try {
      return _prefs.getBool(_kOnboarded) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> saveOnboarded(bool v) => _prefs.setBool(_kOnboarded, v);

  @override
  Future<Map<String, WidgetConfig>> loadWidgetConfigs() async {
    final raw = _prefs.getString(_kConfigs);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      // Per-entry tolerance: one corrupt config must not wipe the rest.
      final result = <String, WidgetConfig>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        try {
          final key = entry.key as String;
          var parsed = WidgetConfig.fromJson(
            (entry.value as Map).cast<String, Object?>(),
          );
          if (parsed.instanceId == parsed.widgetId && key != parsed.widgetId) {
            parsed = parsed.copyWith(instanceId: key);
          }
          result[key] = parsed;
        } catch (_) {
          continue;
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  /// Serializes config writes. Saving is load-modify-write on a
  /// single JSON blob, and callers persist fire-and-forget (face taps
  /// in the gallery, editor saves), so two overlapping saves could
  /// otherwise read the same snapshot and the later write would
  /// silently drop the earlier widget's config.
  Future<void> _configWriteQueue = Future<void>.value();

  @override
  Future<void> saveWidgetConfig(WidgetConfig config) {
    final run = _configWriteQueue.then((_) => _writeWidgetConfig(config));
    // Keep the queue alive even if this write fails; the caller
    // still observes the failure through [run].
    _configWriteQueue = run.catchError((Object _) => Future<void>.value());
    return run;
  }

  Future<void> _writeWidgetConfig(WidgetConfig config) async {
    final all = await loadWidgetConfigs();
    all[config.instanceId] = config;
    await _prefs.setString(
      _kConfigs,
      jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  @override
  Future<List<String>> loadMyWidgetIds() async {
    // Dedupe while preserving order; tolerate a wrong-typed value.
    try {
      final ids = _prefs.getStringList(_kMyWidgets) ?? const <String>[];
      return ids.toSet().toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveMyWidgetIds(List<String> ids) =>
      _prefs.setStringList(_kMyWidgets, ids);

  @override
  Future<List<Map<String, Object?>>> loadFavourites() async {
    final raw = _prefs.getString(_kFavourites);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final e in decoded)
          if (e is Map) e.cast<String, Object?>(),
      ];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveFavourites(List<Map<String, Object?>> favourites) =>
      _prefs.setString(_kFavourites, jsonEncode(favourites));

  static const String _kCacheIndex = '_cache_index';
  static const int _maxCacheEntries = 60;

  @override
  Future<String?> readCache(String key) async {
    try {
      return _prefs.getString('$_cachePrefix$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeCache(String key, String value) async {
    final fullKey = '$_cachePrefix$key';
    await _prefs.setString(fullKey, value);
    final index =
        List<String>.from(_prefs.getStringList(_kCacheIndex) ?? const [])
          ..remove(fullKey)
          ..add(fullKey);
    while (index.length > _maxCacheEntries) {
      await _prefs.remove(index.removeAt(0));
    }
    await _prefs.setStringList(_kCacheIndex, index);
  }

  @override
  Future<void> clearCache() async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith(_cachePrefix))) {
      await _prefs.remove(k);
    }
    await _prefs.remove(_kCacheIndex);
  }
}
