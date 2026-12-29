import 'dart:convert';

import '../../../core/theme/appearance.dart';

/// Per-widget-instance customisation, edited in the widget editor and
/// mirrored to the native widget as a JSON snapshot (home_widget
/// SharedPreferences). The app DB/settings are the source of truth;
/// the snapshot is a projection Glance can read.
class WidgetConfig {
  const WidgetConfig({
    required this.widgetId,
    String? instanceId,
    this.label,
    this.mode = AppearanceMode.oled,
    this.accentArgb = 0xFFF0A202,
    this.backgroundArgb,
    this.opacity = 1.0,
    this.cornerRadius = 28,
    this.size = '4x2',
    this.content = const {},
  }) : instanceId = (instanceId == null || instanceId == '')
           ? widgetId
           : instanceId;

  /// Catalog design id (e.g. `pinned_note`, `tasks`).
  final String widgetId;

  /// Unique instance id (defaults to [widgetId] for the primary instance).
  final String instanceId;

  /// Optional user-chosen name for this instance in My Widgets.
  final String? label;

  final AppearanceMode mode;

  /// Any colour the user picks — never remapped.
  final int accentArgb;

  /// Custom widget background colour, or null to use the appearance
  /// mode's default surface.
  final int? backgroundArgb;

  /// Background opacity 0.4–1.0 (translucent simulation on widgets).
  final double opacity;

  /// Corner radius in dp, within the system widget radius.
  final double cornerRadius;

  /// One of 2x2, 4x2, 4x4.
  final String size;

  /// Widget-specific content the user typed/chose in the editor
  /// (to-do items, note text, countdown target, toggle states, …).
  /// Values must stay JSON-encodable.
  final Map<String, Object?> content;

  WidgetConfig copyWith({
    String? instanceId,
    String? label,
    bool clearLabel = false,
    AppearanceMode? mode,
    int? accentArgb,
    int? backgroundArgb,
    bool clearBackground = false,
    double? opacity,
    double? cornerRadius,
    String? size,
    Map<String, Object?>? content,
  }) => WidgetConfig(
    widgetId: widgetId,
    instanceId: instanceId ?? this.instanceId,
    label: clearLabel ? null : (label ?? this.label),
    mode: mode ?? this.mode,
    accentArgb: accentArgb ?? this.accentArgb,
    backgroundArgb: clearBackground
        ? null
        : (backgroundArgb ?? this.backgroundArgb),
    opacity: (opacity?.isFinite ?? false)
        ? opacity!.clamp(0.4, 1.0)
        : this.opacity,
    cornerRadius: (cornerRadius?.isFinite ?? false)
        ? cornerRadius!.clamp(0, 40)
        : this.cornerRadius,
    size: size ?? this.size,
    content: content ?? this.content,
  );

  Map<String, Object?> toJson() => {
    'widgetId': widgetId,
    if (instanceId != widgetId) 'instanceId': instanceId,
    if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
    'mode': mode.name,
    'accent': accentArgb,
    if (backgroundArgb != null) 'background': backgroundArgb,
    'opacity': opacity,
    'cornerRadius': cornerRadius,
    'size': size,
    'content': content,
  };

  String encode() => jsonEncode(toJson());

  /// Tolerant decode: corrupt or old saves degrade to defaults field
  /// by field instead of throwing (one bad entry must never wipe or
  /// crash the whole app). Unknown sizes fall back to 4x2; non-finite
  /// numbers and non-JSON content values are dropped.
  factory WidgetConfig.fromJson(Map<String, Object?> json) {
    double numOr(Object? v, double fallback) =>
        v is num && v.isFinite ? v.toDouble() : fallback;
    int? argbOrNull(Object? v) =>
        v is num && v.isFinite ? v.toInt() & 0xFFFFFFFF : null;
    final size = json['size'];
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
      mode: AppearanceMode.fromName(
        json['mode'] is String ? json['mode'] as String : null,
      ),
      accentArgb: argbOrNull(json['accent']) ?? 0xFFF0A202,
      backgroundArgb: argbOrNull(json['background']),
      opacity: numOr(json['opacity'], 1.0).clamp(0.4, 1.0),
      cornerRadius: numOr(json['cornerRadius'], 28).clamp(0, 40),
      size: const {'2x2', '4x2', '4x4'}.contains(size) ? size as String : '4x2',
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
