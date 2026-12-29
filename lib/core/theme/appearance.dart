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

/// Default accent. Users can pick any colour, including purple —
/// nothing is remapped any more.
const Color kDefaultAccent = Color(0xFFF0A202);

/// Relative luminance above which dark ink out-contrasts white text
/// (WCAG): the crossover for near-black ink sits at about 0.19, so
/// mid-tones such as the default amber get dark ink, not white.
const double kDarkInkLuminance = 0.194;

/// The most readable text/icon colour on top of [background].
Color readableOn(Color background) =>
    background.computeLuminance() > kDarkInkLuminance
    ? const Color(0xFF1A1203)
    : Colors.white;

/// True where the app paints translucent panels over a wallpaper.
bool isFrosted(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor.a == 0;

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

  /// Wallpaper blur in translucent mode (in-app only; home-screen
  /// widgets cannot blur, they use a translucent fill and border).
  final double translucentBlur;
  final bool dynamicColor;

  /// How much ink sits between the wallpaper and the app. Never below
  /// the point where text placed straight on it stays readable over a
  /// white wallpaper.
  double get backdropScrim =>
      0.68 + (translucentOpacity - 0.4) / (0.95 - 0.4) * 0.2;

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
    seedColor: seedColor ?? this.seedColor,
    translucentOpacity: (translucentOpacity?.isFinite ?? false)
        ? translucentOpacity!.clamp(0.4, 0.95)
        : this.translucentOpacity,
    translucentBlur: (translucentBlur?.isFinite ?? false)
        ? translucentBlur!.clamp(0, 40)
        : this.translucentBlur,
    dynamicColor: dynamicColor ?? this.dynamicColor,
  );

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'seed': seedColor.toARGB32(),
    'opacity': translucentOpacity,
    'blur': translucentBlur,
    'dynamic': dynamicColor,
  };

  /// Tolerant decode: wrong-typed/corrupt fields fall back to
  /// defaults instead of throwing.
  factory AppearanceSettings.fromJson(Map<String, Object?> json) {
    double numOr(Object? v, double fallback) =>
        v is num && v.isFinite ? v.toDouble() : fallback;
    final seed = json['seed'];
    return AppearanceSettings(
      mode: AppearanceMode.fromName(
        json['mode'] is String ? json['mode'] as String : null,
      ),
      seedColor: seed is num && seed.isFinite
          ? Color(seed.toInt() & 0xFFFFFFFF)
          : kDefaultAccent,
      translucentOpacity: numOr(json['opacity'], 0.72).clamp(0.4, 0.95),
      translucentBlur: numOr(json['blur'], 18).clamp(0, 40),
      dynamicColor: json['dynamic'] is bool ? json['dynamic'] as bool : true,
    );
  }
}

/// Preset swatches offered beside the full colour picker.
/// Any other colour can be mixed with the sliders or typed as hex.
const List<Color> kAccentSeeds = [
  Color(0xFFF0A202),
  Color(0xFF57A773),
  Color(0xFF0E8A86),
  Color(0xFFE4572E),
  Color(0xFF2F7D32),
  Color(0xFF1A73E8),
  Color(0xFF6750A4),
  Color(0xFF9C27B0),
  Color(0xFFE91E63),
  Color(0xFFC2410C),
  Color(0xFF8D6E4C),
  Color(0xFF000000),
  Color(0xFFFFFFFF),
];
