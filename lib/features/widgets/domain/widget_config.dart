import 'dart:convert';

import '../../../core/theme/appearance.dart';
import 'widget_catalog.dart';

/// Per-widget-instance customisation, edited in the widget editor and
/// mirrored to the native widget as a JSON snapshot (home_widget
/// SharedPreferences). The app DB/settings are the source of truth;
/// the snapshot is a projection Glance can read.
///
/// Appearance, accent and opacity follow the app until the user picks
/// their own: only a chosen value is stored, and [withApp] supplies the
/// rest.
class WidgetConfig {
  const WidgetConfig({
    required this.widgetId,
    String? instanceId,
    this.label,
    AppearanceMode? mode,
    int? accentArgb,
    this.backgroundArgb,
    double? opacity,
    this.cornerRadius = 28,
    String? size,
    this.content = const {},
  }) : instanceId = (instanceId == null || instanceId == '')
           ? widgetId
           : instanceId,
       customMode = mode,
       customAccentArgb = accentArgb,
       customOpacity = opacity,
       customSize = size,
       _appMode = kDefaultMode,
       _appAccentArgb = 0xFFF0A202;

  const WidgetConfig._({
    required this.widgetId,
    required this.instanceId,
    required this.label,
    required this.customMode,
    required this.customAccentArgb,
    required this.backgroundArgb,
    required this.customOpacity,
    required this.cornerRadius,
    required this.customSize,
    required this.content,
    required this._appMode,
    required this._appAccentArgb,
  });

  /// Catalog design id (e.g. `pinned_note`, `tasks`).
  final String widgetId;

  /// Unique instance id (defaults to [widgetId] for the primary instance).
  final String instanceId;

  /// Optional user-chosen name for this instance in My Widgets.
  final String? label;

  /// What the user chose for this widget, or null to follow the app.
  final AppearanceMode? customMode;
  final int? customAccentArgb;

  /// What the user chose, or null for the appearance's own default.
  final double? customOpacity;

  final AppearanceMode _appMode;
  final int _appAccentArgb;

  AppearanceMode get mode => customMode ?? _appMode;

  /// Any colour the user picks — never remapped.
  int get accentArgb => customAccentArgb ?? _appAccentArgb;

  /// Background opacity, 0 (nothing behind the content) to 1.
  double get opacity =>
      customOpacity ??
      (mode == AppearanceMode.translucent ? kTranslucentWidgetOpacity : 1);

  /// Custom widget background colour, or null to use the appearance
  /// mode's default surface.
  final int? backgroundArgb;

  /// Corner radius in dp, within the system widget radius.
  final double cornerRadius;

  /// The size to preview, or null for the one Android places.
  final String? customSize;

  /// One of the design's own sizes.
  String get size {
    final sizes = widgetById(widgetId).sizes;
    return sizes.contains(customSize) ? customSize! : sizes.first;
  }

  /// Widget-specific content the user typed/chose in the editor
  /// (to-do items, note text, countdown target, toggle states, …).
  /// Values must stay JSON-encodable.
  final Map<String, Object?> content;

  /// This config with the app's current look behind its own choices.
  WidgetConfig withApp(AppearanceSettings app) =>
      _copy(appMode: app.mode, appAccentArgb: app.seedColor.toARGB32());

  WidgetConfig _copy({
    String? instanceId,
    String? Function()? label,
    AppearanceMode? Function()? mode,
    int? Function()? accentArgb,
    int? Function()? backgroundArgb,
    double? Function()? opacity,
    double? cornerRadius,
    String? size,
    Map<String, Object?>? content,
    AppearanceMode? appMode,
    int? appAccentArgb,
  }) => WidgetConfig._(
    widgetId: widgetId,
    instanceId: instanceId ?? this.instanceId,
    label: label == null ? this.label : label(),
    customMode: mode == null ? customMode : mode(),
    customAccentArgb: accentArgb == null ? customAccentArgb : accentArgb(),
    backgroundArgb: backgroundArgb == null
        ? this.backgroundArgb
        : backgroundArgb(),
    customOpacity: opacity == null ? customOpacity : opacity(),
    cornerRadius: cornerRadius ?? this.cornerRadius,
    customSize: size ?? customSize,
    content: content ?? this.content,
    appMode: appMode ?? _appMode,
    appAccentArgb: appAccentArgb ?? _appAccentArgb,
  );

  WidgetConfig copyWith({
    String? instanceId,
    String? label,
    bool clearLabel = false,
    AppearanceMode? mode,
    bool followAppMode = false,
    int? accentArgb,
    bool followAppAccent = false,
    int? backgroundArgb,
    bool clearBackground = false,
    double? opacity,
    double? cornerRadius,
    String? size,
    Map<String, Object?>? content,
  }) => _copy(
    instanceId: instanceId,
    label: () => clearLabel ? null : (label ?? this.label),
    mode: () => followAppMode ? null : (mode ?? customMode),
    accentArgb: () => followAppAccent ? null : (accentArgb ?? customAccentArgb),
    backgroundArgb: () =>
        clearBackground ? null : (backgroundArgb ?? this.backgroundArgb),
    opacity: () =>
        (opacity?.isFinite ?? false) ? opacity!.clamp(0.0, 1.0) : customOpacity,
    cornerRadius: (cornerRadius?.isFinite ?? false)
        ? cornerRadius!.clamp(0, 40)
        : this.cornerRadius,
    size: size,
    content: content,
  );

  Map<String, Object?> toJson() => {
    'widgetId': widgetId,
    if (instanceId != widgetId) 'instanceId': instanceId,
    if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
    'mode': ?customMode?.name,
    'accent': ?customAccentArgb,
    'background': ?backgroundArgb,
    'opacity': ?customOpacity,
    'cornerRadius': cornerRadius,
    'size': ?customSize,
    'content': content,
  };

  String encode() => jsonEncode(toJson());

  /// Everything spelled out, for the home-screen widget: it cannot look
  /// up the app's appearance itself.
  Map<String, Object?> toNativeJson() => {
    ...toJson(),
    'mode': mode.name,
    'accent': accentArgb,
    'opacity': opacity,
  };

  /// Tolerant decode: corrupt or old saves degrade to defaults field
  /// by field instead of throwing (one bad entry must never wipe or
  /// crash the whole app). Unknown sizes fall back to the first; non-finite
  /// numbers and non-JSON content values are dropped.
  factory WidgetConfig.fromJson(Map<String, Object?> json) {
    double numOr(Object? v, double fallback) =>
        v is num && v.isFinite ? v.toDouble() : fallback;
    int? argbOrNull(Object? v) =>
        v is num && v.isFinite ? v.toInt() & 0xFFFFFFFF : null;
    final size = json['size'];
    final opacity = json['opacity'];
    final widgetId =
        json['widgetId'] is String && (json['widgetId'] as String).isNotEmpty
        ? json['widgetId'] as String
        : 'unknown';
    final rawInstance = json['instanceId'];
    final instanceId = rawInstance is String && rawInstance.isNotEmpty
        ? rawInstance
        : widgetId;
    final rawLabel = json['label'];
    final label = rawLabel is String && rawLabel.trim().isNotEmpty
        ? rawLabel.trim()
        : null;
    return WidgetConfig(
      widgetId: widgetId,
      instanceId: instanceId,
      label: label,
      mode: AppearanceMode.values.asNameMap()[json['mode']],
      accentArgb: argbOrNull(json['accent']),
      backgroundArgb: argbOrNull(json['background']),
      opacity: opacity is num && opacity.isFinite
          ? opacity.toDouble().clamp(0.0, 1.0)
          : null,
      cornerRadius: numOr(json['cornerRadius'], 28).clamp(0, 40),
      size: size is String ? size : null,
      content: sanitiseContent(json['content']),
    );
  }

  /// Keep only JSON-shaped content: string keys, and values that are
  /// null/bool/finite num/String/List/Map recursively. Anything else
  /// (from a corrupt or hand-edited save) is dropped.
  static Map<String, Object?> sanitiseContent(Object? raw) {
    if (raw is! Map) return const {};
    Object? clean(Object? v) => switch (v) {
      null || bool() || String() => v,
      num n when n.isFinite => n,
      List l => [for (final e in l) clean(e)],
      Map m => {
        for (final e in m.entries)
          if (e.key is String) e.key as String: clean(e.value),
      },
      _ => null,
    };
    return {
      for (final e in raw.entries)
        if (e.key is String) e.key as String: clean(e.value),
    };
  }

  static WidgetConfig decode(String source, {required String fallbackId}) {
    try {
      return WidgetConfig.fromJson(
        (jsonDecode(source) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return WidgetConfig(widgetId: fallbackId);
    }
  }
}
