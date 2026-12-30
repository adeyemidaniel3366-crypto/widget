import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart' show SampleWallpaperPainter;
import '../../../core/theme/appearance.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import '../domain/widget_content.dart';
import 'widget_faces.dart';

/// In-app preview of a widget design. This is what the gallery and
/// editor show; the live home-screen surface is native Glance and
/// mirrors the same layout/tokens (Battery Ring ships first).
/// Faces are interactive: taps call [onContentChanged] so the
/// caller can persist the new content.
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.design,
    required this.config,
    this.height,
    this.onContentChanged,
  });

  final WidgetDesign design;
  final WidgetConfig config;

  /// Defaults from the widget size so 4x4 faces get room to breathe.
  final double? height;
  final ContentChanged? onContentChanged;

  double _baseHeight() =>
      height ??
      switch (config.size) {
        '2x2' => 176,
        '4x4' => 330,
        _ => design.id == 'quick_toggles' ? 232 : 196,
      };

  /// The background, and text that stays readable on it once [behind]
  /// shows through.
  (Color bg, Color fg, bool onLight) _palette(
    BuildContext context, {
    required Color behind,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // A custom background colour wins over the mode default.
    final bg = config.backgroundArgb != null
        ? Color(config.backgroundArgb!)
        : switch (config.mode) {
            AppearanceMode.white => const Color(0xFFFFFFFF),
            AppearanceMode.oled => const Color(0xFF0E0F12),
            AppearanceMode.translucent => const Color(0xFF14161A),
            AppearanceMode.system =>
              dark
                  ? Theme.of(context).colorScheme.surfaceContainerHigh
                        .withValues(alpha: 1)
                  : const Color(0xFFFFFFFF),
          };
    final seen = Color.alphaBlend(bg.withValues(alpha: config.opacity), behind);
    final onLight = seen.computeLuminance() > kDarkInkLuminance;
    return (
      bg,
      onLight ? const Color(0xFF1C1B19) : const Color(0xFFF4F1EA),
      onLight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(config.accentArgb);
    final frostedApp = isFrosted(context);
    final isTranslucent = config.mode == AppearanceMode.translucent;
    final fillAlpha = config.opacity;
    final (bg, fg, onLight) = _palette(
      context,
      // Roughly what shows through a see-through background.
      behind: frostedApp || isTranslucent
          ? const Color(0xFF20242C)
          : Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1C1E1D)
          : const Color(0xFFDED6C8),
    );
    // Fades out with the background, so 0% leaves only the content.
    final edge = (fillAlpha / kTranslucentWidgetOpacity).clamp(0.0, 1.0);
    // Grow with accessibility text scaling (capped) so faces do not
    // overflow at 1.3-2x font sizes.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final noAnim = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(config.cornerRadius);

    final edgeToEdge = kEdgeToEdge.contains(design.id);

    final inner = AnimatedContainer(
      duration: noAnim ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: _baseHeight() * scale,
      width: double.infinity,
      padding: edgeToEdge ? EdgeInsets.zero : const EdgeInsets.all(14),
      clipBehavior: edgeToEdge ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: isTranslucent ? null : bg.withValues(alpha: fillAlpha),
        gradient: isTranslucent
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  bg.withValues(alpha: (fillAlpha * 1.25).clamp(0, 1)),
                  bg.withValues(alpha: fillAlpha),
                ],
              )
            : null,
        borderRadius: radius,
        border: Border.all(
          width: isTranslucent ? 1.2 : 1.0,
          color: isTranslucent
              ? Colors.white.withValues(alpha: (onLight ? 0.45 : 0.24) * edge)
              : fg.withValues(alpha: (onLight ? 0.08 : 0.14) * edge),
        ),
      ),
      child: buildWidgetFace(
        design: design,
        config: config,
        fg: fg,
        accent: accent,
        onLight: onLight,
        // A sky or album cover is a background too: it would hide the
        // see-through one the user asked for.
        contentColour:
            config.backgroundArgb == null && !isTranslucent && fillAlpha == 1,
        onContentChanged: onContentChanged,
      ),
    );

    final framed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        // A shadow would show through a see-through panel.
        boxShadow: isTranslucent || fillAlpha < 1
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: onLight ? 0.65 : 0.06),
                  blurRadius: 0,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      // Over the app's own wallpaper the panel needs nothing behind it.
      // On a plain page it gets a sample one, as on a home screen.
      child: isTranslucent && !frostedApp
          ? ClipRRect(
              borderRadius: radius,
              child: CustomPaint(
                painter: SampleWallpaperPainter(accent),
                child: inner,
              ),
            )
          : inner,
    );
    // A 2x2 widget is square on a home screen, so show it square
    // instead of stretching it to the full card width.
    if (config.size != '2x2') return framed;
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 188 * scale),
        child: framed,
      ),
    );
  }
}

/// Convenience for callers that persist content changes immediately.
ContentChanged saveContent(
  void Function(WidgetConfig) save,
  WidgetConfig config,
) =>
    (ContentMap content) => save(config.copyWith(content: content));
