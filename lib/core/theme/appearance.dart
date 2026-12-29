import 'package:material_ui/material_ui.dart';

/// The four appearance modes from the spec (DESIGN_RESEARCH.md §4).
enum AppearanceMode {
  white('White', 'Pure white, soft tonal cards'),
  oled('OLED black', 'True black, thin outlines'),
  translucent('Translucent', 'Frosted panels over your wallpaper'),
  system('System', 'Follows your phone, chosen accent');

  const AppearanceMode(this.label, this.description);
  final String label;
  final String description;

  static AppearanceMode fromName(String? name) => AppearanceMode.values
      .firstWhere((m) => m.name == name, orElse: () => AppearanceMode.system);
}

/// Warm amber. The old Material purple seed is intentionally gone.
const Color kDefaultAccent = Color(0xFFF0A202);

/// Seeds that used to paint the whole app purple. Remapped on load.
const Set<int> kRetiredPurpleAccents = {
  0xFF6750A4,
  0xFF5B5BD6,
  0xFFA33A7A,
  0xFF7C4DFF,
  0xFF6200EE,
  0xFF673AB7,
  0xFF9C27B0,
};

Color sanitizeAccent(Color color) {
  final argb = color.toARGB32();
  if (kRetiredPurpleAccents.contains(argb)) return kDefaultAccent;
  return color;
}

int sanitizeAccentArgb(int argb) => sanitizeAccent(Color(argb)).toARGB32();

/// User appearance settings, persisted locally.
class AppearanceSettings {
  const AppearanceSettings({
    this.mode = AppearanceMode.system,
    this.seedColor = kDefaultAccent,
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

  bool get isDarkMode =>
      mode == AppearanceMode.oled || mode == AppearanceMode.translucent;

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
    seedColor: sanitizeAccent(seedColor ?? this.seedColor),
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
        seedColor: sanitizeAccent(
          Color((json['seed'] as num?)?.toInt() ?? kDefaultAccent.toARGB32()),
        ),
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
/// No violet, indigo, or magenta.
const List<Color> kAccentSeeds = [
  Color(0xFFF0A202),
  Color(0xFF0E8A86),
  Color(0xFFE4572E),
  Color(0xFF2F7D32),
  Color(0xFF1A73E8),
  Color(0xFFC2410C),
  Color(0xFF8D6E4C),
  Color(0xFF3D5A4C),
];
