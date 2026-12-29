import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../theme/appearance.dart';
import '../../features/widgets/domain/widget_config.dart';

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

  static Future<SharedPrefsStorage> create() async =>
      SharedPrefsStorage(await SharedPreferences.getInstance());

  static const _kAppearance = 'appearance';
  static const _kOnboarded = 'onboarded';
  static const _kConfigs = 'widget_configs';
  static const _kMyWidgets = 'my_widgets';
  static const _kFavourites = 'favourites';
  static const _cachePrefix = 'cache_';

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
  Future<bool> loadOnboarded() async => _prefs.getBool(_kOnboarded) ?? false;

  @override
  Future<void> saveOnboarded(bool v) => _prefs.setBool(_kOnboarded, v);

  @override
  Future<Map<String, WidgetConfig>> loadWidgetConfigs() async {
    final raw = _prefs.getString(_kConfigs);
    if (raw == null) return {};
    try {
      final map = (jsonDecode(raw) as Map).cast<String, Object?>();
      return map.map(
        (id, v) => MapEntry(
          id,
          WidgetConfig.fromJson((v as Map).cast<String, Object?>()),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> saveWidgetConfig(WidgetConfig config) async {
    final all = await loadWidgetConfigs();
    all[config.widgetId] = config;
    await _prefs.setString(
      _kConfigs,
      jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  @override
  Future<List<String>> loadMyWidgetIds() async =>
      _prefs.getStringList(_kMyWidgets) ?? const [];

  @override
  Future<void> saveMyWidgetIds(List<String> ids) =>
      _prefs.setStringList(_kMyWidgets, ids);

  @override
  Future<List<Map<String, Object?>>> loadFavourites() async {
    final raw = _prefs.getString(_kFavourites);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => (e as Map).cast<String, Object?>())
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveFavourites(List<Map<String, Object?>> favourites) =>
      _prefs.setString(_kFavourites, jsonEncode(favourites));

  @override
  Future<String?> readCache(String key) async =>
      _prefs.getString('$_cachePrefix$key');

  @override
  Future<void> writeCache(String key, String value) =>
      _prefs.setString('$_cachePrefix$key', value);

  @override
  Future<void> clearCache() async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith(_cachePrefix))) {
      await _prefs.remove(k);
    }
  }
}
