import 'package:material_ui/material_ui.dart';

/// The four appearance modes from the spec (DESIGN_RESEARCH.md §4).
enum AppearanceMode {
  white('White', 'Pure white, soft tonal cards'),
  oled('OLED black', 'True black, thin outlines'),
  translucent('Translucent', 'Frosted panels over your wallpaper'),
  system('System', 'Follows your phone, dynamic colour');

  const AppearanceMode(this.label, this.description);
  final String label;
  final String description;

  static AppearanceMode fromName(String? name) => AppearanceMode.values
      .firstWhere((m) => m.name == name, orElse: () => AppearanceMode.system);
}

/// User appearance settings, persisted locally.
class AppearanceSettings {
  const AppearanceSettings({
    this.mode = AppearanceMode.system,
    this.seedColor = const Color(0xFF6750A4),
    this.translucentOpacity = 0.72,
    this.translucentBlur = 18,
    this.dynamicColor = true,
  });

  final AppearanceMode mode;
  final Color seedColor;

  /// Panel opacity in translucent mode (0.4–0.95).
  final double translucentOpacity;

  /// Backdrop blur sigma in translucent mode (in-app only; home-screen
  /// widgets cannot blur, they simulate with translucent fill + border).
  final double translucentBlur;
  final bool dynamicColor;

  bool get isDarkMode => mode == AppearanceMode.oled;

  /// Scaffold background for the mode. White and OLED are exact per spec.
  Color? get scaffoldBackground => switch (mode) {
    AppearanceMode.white => const Color(0xFFFFFFFF),
    AppearanceMode.oled => const Color(0xFF000000),
    AppearanceMode.translucent => Colors.transparent,
    AppearanceMode.system => null,
  };

  AppearanceSettings copyWith({
    AppearanceMode? mode,
    Color? seedColor,
    double? translucentOpacity,
    double? translucentBlur,
    bool? dynamicColor,
  }) => AppearanceSettings(
    mode: mode ?? this.mode,
    seedColor: seedColor ?? this.seedColor,
    translucentOpacity: (translucentOpacity ?? this.translucentOpacity).clamp(
      0.4,
      0.95,
    ),
    translucentBlur: (translucentBlur ?? this.translucentBlur).clamp(0, 40),
    dynamicColor: dynamicColor ?? this.dynamicColor,
  );

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'seed': seedColor.toARGB32(),
    'opacity': translucentOpacity,
    'blur': translucentBlur,
    'dynamic': dynamicColor,
  };

  factory AppearanceSettings.fromJson(Map<String, Object?> json) =>
      AppearanceSettings(
        mode: AppearanceMode.fromName(json['mode'] as String?),
        seedColor: Color((json['seed'] as num?)?.toInt() ?? 0xFF6750A4),
        translucentOpacity: ((json['opacity'] as num?)?.toDouble() ?? 0.72)
            .clamp(0.4, 0.95),
        translucentBlur: ((json['blur'] as num?)?.toDouble() ?? 18).clamp(
          0,
          40,
        ),
        dynamicColor: json['dynamic'] as bool? ?? true,
      );
}

/// Accent seeds offered in Settings and the widget editor.
const List<Color> kAccentSeeds = [
  Color(0xFF6750A4),
  Color(0xFF00696D),
  Color(0xFFB3261E),
  Color(0xFF8A5A00),
  Color(0xFF146C2E),
  Color(0xFF0B57D0),
  Color(0xFFA33A7A),
  Color(0xFF5B5BD6),
];
