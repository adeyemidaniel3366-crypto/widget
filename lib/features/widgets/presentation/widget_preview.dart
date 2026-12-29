import 'package:material_ui/material_ui.dart';

import '../../../core/theme/appearance.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import 'widget_faces.dart';

/// In-app preview of a widget design. This is what the gallery and
/// editor show; the live home-screen surface is native Glance and
/// mirrors the same layout/tokens (Battery Ring ships first).
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.design,
    required this.config,
    this.height = 168,
  });

  final WidgetDesign design;
  final WidgetConfig config;
  final double height;

  (Color bg, Color fg, bool onLight) _palette(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final platformDark =
        Theme.of(context).brightness == Brightness.dark;
    return switch (config.mode) {
      AppearanceMode.white => (
        const Color(0xFFFFFBF6),
        const Color(0xFF1C1B19),
        true,
      ),
      AppearanceMode.oled => (const Color(0xFF0E0F12), const Color(0xFFF4F1EA), false),
      AppearanceMode.translucent => (
        const Color(0xCC14161A),
        const Color(0xFFF4F1EA),
        false,
      ),
      AppearanceMode.system => platformDark
          ? (scheme.surfaceContainerHigh, scheme.onSurface, false)
          : (const Color(0xFFFFFBF6), const Color(0xFF1C1B19), true),
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(config.accentArgb);
    final (bg, fg, onLight) = _palette(context);
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: config.opacity),
        borderRadius: BorderRadius.circular(config.cornerRadius),
        border: Border.all(color: fg.withValues(alpha: onLight ? 0.08 : 0.14)),
        boxShadow: [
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
      child: buildWidgetFace(
        design: design,
        config: config,
        fg: fg,
        accent: accent,
        onLight: onLight,
      ),
    );
  }
}
