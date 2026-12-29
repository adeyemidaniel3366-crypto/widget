import 'dart:convert';

import '../../../core/theme/appearance.dart';

/// Per-widget-instance customisation, edited in the widget editor and
/// mirrored to the native widget as a JSON snapshot (home_widget
/// SharedPreferences). The app DB/settings are the source of truth;
/// the snapshot is a projection Glance can read.
class WidgetConfig {
  const WidgetConfig({
    required this.widgetId,
    this.mode = AppearanceMode.oled,
    this.accentArgb = 0xFFF0A202,
    this.backgroundArgb,
    this.opacity = 1.0,
    this.cornerRadius = 28,
    this.size = '4x2',
    this.content = const {},
  });

  final String widgetId;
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
    mode: mode ?? this.mode,
    accentArgb: accentArgb ?? this.accentArgb,
    backgroundArgb: clearBackground
        ? null
        : (backgroundArgb ?? this.backgroundArgb),
    opacity: (opacity ?? this.opacity).clamp(0.4, 1.0),
    cornerRadius: (cornerRadius ?? this.cornerRadius).clamp(0, 40),
    size: size ?? this.size,
    content: content ?? this.content,
  );

  Map<String, Object?> toJson() => {
    'widgetId': widgetId,
    'mode': mode.name,
    'accent': accentArgb,
    if (backgroundArgb != null) 'background': backgroundArgb,
    'opacity': opacity,
    'cornerRadius': cornerRadius,
    'size': size,
    'content': content,
  };

  String encode() => jsonEncode(toJson());

  factory WidgetConfig.fromJson(Map<String, Object?> json) => WidgetConfig(
    widgetId: json['widgetId'] as String? ?? 'unknown',
    mode: AppearanceMode.fromName(json['mode'] as String?),
    accentArgb: (json['accent'] as num?)?.toInt() ?? 0xFFF0A202,
    backgroundArgb: (json['background'] as num?)?.toInt(),
    opacity: ((json['opacity'] as num?)?.toDouble() ?? 1.0).clamp(0.4, 1.0),
    cornerRadius: ((json['cornerRadius'] as num?)?.toDouble() ?? 28).clamp(
      0,
      40,
    ),
    size: json['size'] as String? ?? '4x2',
    content: (json['content'] as Map?)?.cast<String, Object?>() ?? const {},
  );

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
