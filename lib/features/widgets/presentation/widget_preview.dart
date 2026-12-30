import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart' show SampleWallpaperPainter;
import '../../../core/theme/appearance.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import '../domain/widget_content.dart';
import 'faces/face_shared.dart' show homeScreenSize;
import 'widget_faces.dart';

/// A widget as it looks on the home screen, scaled to fit the app. It is
/// laid out at its real size there and then scaled as a whole, so text
/// wraps and lines up the same way. Faces are interactive: taps call
/// [onContentChanged] so the caller can persist the new content.
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.design,
    required this.config,
    this.onContentChanged,
    this.fill = false,
  });

  final WidgetDesign design;
  final WidgetConfig config;
  final ContentChanged? onContentChanged;

  /// Use the whole width, rather than show how the sizes compare.
  final bool fill;

  /// The background, and text that stays readable on it once [behind]
  /// shows through. The same rules as resolveGlancePalette in Kotlin.
  (Color bg, Color fg) _palette(BuildContext context, Color behind) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // A custom background colour wins over the mode default.
    final bg = config.backgroundArgb != null
        ? Color(config.backgroundArgb!)
        : switch (config.mode) {
            AppearanceMode.white => const Color(0xFFFFFFFF),
            AppearanceMode.oled => const Color(0xFF0E0F12),
            AppearanceMode.translucent => const Color(0xFF14161A),
            AppearanceMode.system =>
              dark ? const Color(0xFF0E0F12) : const Color(0xFFFFFFFF),
          };
    final frame = bg.withValues(alpha: config.opacity);
    final light =
        Color.alphaBlend(frame, behind).computeLuminance() > kDarkInkLuminance;
    return (frame, light ? const Color(0xFF1C1B19) : const Color(0xFFF4F1EA));
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(config.accentArgb);
    final frostedApp = isFrosted(context);
    final isTranslucent = config.mode == AppearanceMode.translucent;
    final (frame, fg) = _palette(
      context,
      // Roughly what shows through a see-through background.
      frostedApp || isTranslucent
          ? const Color(0xFF20242C)
          : Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1C1E1D)
          : const Color(0xFFDED6C8),
    );
    final radius = BorderRadius.circular(config.cornerRadius);
    // The Search Bar is slimmer than its space, and see-through around it.
    final room = design.id == 'search_bar'
        ? const Size(352, 64)
        : homeScreenSize(config.size);
    final media = MediaQuery.of(context);

    final card = AnimatedContainer(
      duration: media.disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: room.width,
      height: room.height,
      padding: EdgeInsets.all(switch (design.id) {
        'photo_frame' || 'photo_slideshow' => 0,
        'search_bar' => 8,
        'battery_ring' || 'countdown' || 'daily_quote' || 'habit_streak' => 16,
        _ => 14,
      }),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: frame, borderRadius: radius),
      child: Semantics(
        container: true,
        child: buildWidgetFace(
          design: design,
          config: config,
          fg: fg,
          accent: accent,
          size: config.size,
          onContentChanged: onContentChanged,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        // Every size at the same scale, as they sit side by side on a
        // home screen; a little larger than life at most.
        final across = fill ? room.width : homeScreenSize('4x2').width;
        final scale = (box.maxWidth / across).clamp(0.0, 1.15);
        return Align(
          heightFactor: 1,
          child: SizedBox(
            width: room.width * scale,
            height: room.height * scale,
            child: FittedBox(
              child: MediaQuery(
                data: media.copyWith(
                  textScaler: media.textScaler.clamp(maxScaleFactor: 1.6),
                ),
                child: DefaultTextStyle(
                  // Android draws widgets in its own font.
                  style: const TextStyle(fontFamily: 'Roboto'),
                  // Over the app's own wallpaper the panel needs nothing
                  // behind it. On a plain page it gets a sample one.
                  child: isTranslucent && !frostedApp
                      ? ClipRRect(
                          borderRadius: radius,
                          child: CustomPaint(
                            painter: SampleWallpaperPainter(accent),
                            child: card,
                          ),
                        )
                      : card,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Convenience for callers that persist content changes immediately.
ContentChanged saveContent(
  void Function(WidgetConfig) save,
  WidgetConfig config,
) =>
    (ContentMap content) => save(config.copyWith(content: content));
