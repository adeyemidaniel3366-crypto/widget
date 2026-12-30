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
      .firstWhere((m) => m.name == name, orElse: () => kDefaultMode);
}

/// What a new install looks like: see-through, over the wallpaper.
const AppearanceMode kDefaultMode = AppearanceMode.translucent;

/// Background opacity of a translucent widget until the user moves the
/// slider. Every other mode starts solid.
const double kTranslucentWidgetOpacity = 0.3;

/// Default accent. Users can pick any colour, including purple —
/// nothing is remapped any more.
const Color kDefaultAccent = Color(0xFFF0A202);

/// The dark layer between the wallpaper and the app in Translucent mode,
/// and the faintest text drawn on it.
const Color kBackdropInk = Color(0xFF0B0C10);
const Color kFrostedMuted = Color(0xFFDDD8CE);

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
    this.mode = kDefaultMode,
    this.seedColor = kDefaultAccent,
    this.translucentOpacity = 0,
    this.translucentBlur = 18,
    this.dynamicColor = true,
  });

  final AppearanceMode mode;
  final Color seedColor;

  /// Panel opacity in translucent mode (0–1).
  final double translucentOpacity;

  /// Wallpaper blur in translucent mode (in-app only; home-screen
  /// widgets cannot blur, they use a translucent fill and border).
  final double translucentBlur;
  final bool dynamicColor;

  /// How much ink sits between the wallpaper and the app. At 0 opacity
  /// it is only what text needs to stay readable on [wallpaper] (its
  /// brightest main colour), so a dark wallpaper is barely touched.
  double scrimOver(Color wallpaper) {
    var least = 0.2;
    while (least < 0.88 &&
        _contrast(kFrostedMuted, _over(kBackdropInk, least, wallpaper)) < 4.6) {
      least += 0.02;
    }
    return least + (0.88 - least) * translucentOpacity;
  }

  static Color _over(Color ink, double alpha, Color below) =>
      Color.alphaBlend(ink.withValues(alpha: alpha), below);

  static double _contrast(Color light, Color dark) =>
      (light.computeLuminance() + 0.05) / (dark.computeLuminance() + 0.05);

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
        ? translucentOpacity!.clamp(0, 1)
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
      translucentOpacity: numOr(json['opacity'], 0).clamp(0, 1),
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
