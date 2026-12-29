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

  (Color bg, Color fg, bool onLight) _palette(BuildContext context) {
    // A custom background colour wins over the mode default, and the
    // text colour flips automatically to stay readable on it.
    if (config.backgroundArgb != null) {
      final bg = Color(config.backgroundArgb!);
      final onLight = bg.computeLuminance() > kDarkInkLuminance;
      return (
        bg,
        onLight ? const Color(0xFF1C1B19) : const Color(0xFFF4F1EA),
        onLight,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final platformDark = Theme.of(context).brightness == Brightness.dark;
    return switch (config.mode) {
      AppearanceMode.white => (
        const Color(0xFFFFFFFF),
        const Color(0xFF1C1B19),
        true,
      ),
      AppearanceMode.oled => (
        const Color(0xFF0E0F12),
        const Color(0xFFF4F1EA),
        false,
      ),
      AppearanceMode.translucent => (
        const Color(0xFF14161A),
        const Color(0xFFF4F1EA),
        false,
      ),
      AppearanceMode.system =>
        platformDark
            ? (
                scheme.surfaceContainerHigh.withValues(alpha: 1),
                scheme.onSurface,
                false,
              )
            : (const Color(0xFFFFFFFF), const Color(0xFF1C1B19), true),
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(config.accentArgb);
    final (bg, fg, onLight) = _palette(context);
    final frostedApp = isFrosted(context);
    final isTranslucent =
        config.mode == AppearanceMode.translucent ||
        (frostedApp && config.mode == AppearanceMode.system);
    final fillAlpha = isTranslucent
        ? (config.opacity * 0.58).clamp(0.3, 0.74)
        : config.opacity;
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
                  bg.withValues(alpha: (fillAlpha + 0.10).clamp(0.24, 0.84)),
                  bg.withValues(alpha: fillAlpha),
                ],
              )
            : null,
        borderRadius: radius,
        border: Border.all(
          width: isTranslucent ? 1.2 : 1.0,
          color: isTranslucent
              ? Colors.white.withValues(alpha: onLight ? 0.45 : 0.24)
              : fg.withValues(alpha: onLight ? 0.08 : 0.14),
        ),
      ),
      child: buildWidgetFace(
        design: design,
        config: config,
        fg: fg,
        accent: accent,
        onLight: onLight,
        contentColour: config.backgroundArgb == null && !isTranslucent,
        onContentChanged: onContentChanged,
      ),
    );

    final framed = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        // A shadow would show through a translucent panel.
        boxShadow: isTranslucent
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
