import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/appearance.dart';
import '../../battery/battery_state.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';

/// In-app preview of a widget design. This is what the gallery and
/// editor show; the live home-screen surface is native Glance and
/// mirrors the same layout/tokens (Battery Ring ships first).
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.design,
    required this.config,
    this.height = 150,
  });

  final WidgetDesign design;
  final WidgetConfig config;
  final double height;

  Color _background(BuildContext context) {
    final accent = Color(config.accentArgb);
    return switch (config.mode) {
      AppearanceMode.white => Colors.white,
      AppearanceMode.oled => Colors.black,
      AppearanceMode.translucent => accent.withValues(
        alpha: 0.35 * config.opacity + 0.2,
      ),
      AppearanceMode.system => Color.alphaBlend(
        accent.withValues(alpha: 0.18),
        Theme.of(context).colorScheme.surface,
      ),
    };
  }

  Color _foreground(BuildContext context) => switch (config.mode) {
    AppearanceMode.white => const Color(0xFF1B1B1F),
    AppearanceMode.oled => Colors.white,
    _ => Theme.of(context).colorScheme.onSurface,
  };

  @override
  Widget build(BuildContext context) {
    final fg = _foreground(context);
    final accent = Color(config.accentArgb);
    final wide = config.size != '2x2';
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _background(context).withValues(alpha: config.opacity),
        borderRadius: BorderRadius.circular(config.cornerRadius),
        border: Border.all(color: fg.withValues(alpha: 0.14)),
      ),
      child: _content(context, fg, accent, wide),
    );
  }

  Widget _content(BuildContext context, Color fg, Color accent, bool wide) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    switch (design.id) {
      case 'battery_ring':
        const snap = BatterySnapshot(
          levelPercent: 82,
          isCharging: true,
          minutesRemaining: 42,
        );
        return Row(
          children: [
            _Ring(
              fraction: snap.fraction,
              color: accent,
              label: snap.levelLabel,
              fg: fg,
            ),
            if (wide) ...[
              const SizedBox(width: 16),
              Expanded(
                child: _lines(fg, snap.statusLabel, snap.remainingLabel ?? ''),
              ),
            ],
          ],
        );
      case 'stacked_clock':
        return _lines(fg, hh, mm, hero: true);
      case 'world_clock':
        return _lines(
          fg,
          'Lagos  $hh:$mm',
          'London  ${((now.hour - 1) % 24).toString().padLeft(2, '0')}:$mm',
        );
      case 'daily_quote':
        return _lines(fg, '“Small steps, every day.”', '— Daily Quote');
      case 'weather_now':
      case 'today_glance':
        return Row(
          children: [
            Icon(design.icon, color: accent, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: _lines(
                fg,
                'Weather not configured',
                'Choose a provider in Settings',
              ),
            ),
          ],
        );
      case 'countdown':
        return Row(
          children: [
            _Ring(fraction: 0.64, color: accent, label: '36', fg: fg),
            if (wide) ...[
              const SizedBox(width: 16),
              Expanded(child: _lines(fg, 'days to go', 'Your event')),
            ],
          ],
        );
      case 'habit_streak':
      case 'steps_activity':
        return Row(
          children: [
            _Ring(
              fraction: 0.72,
              color: accent,
              label: design.id == 'habit_streak' ? '12' : '7.2k',
              fg: fg,
            ),
            if (wide) ...[
              const SizedBox(width: 16),
              Expanded(child: _lines(fg, design.name, design.tagline)),
            ],
          ],
        );
      case 'pomodoro':
        return Row(
          children: [
            _Ring(fraction: 0.4, color: accent, label: '15:00', fg: fg),
            if (wide) ...[
              const SizedBox(width: 16),
              Expanded(child: _lines(fg, 'Focus', 'Session 2 of 4')),
            ],
          ],
        );
      default:
        return Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(design.icon, color: accent, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(child: _lines(fg, design.name, design.tagline)),
          ],
        );
    }
  }

  Widget _lines(Color fg, String title, String subtitle, {bool hero = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: hero ? 44 : 20,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg.withValues(alpha: 0.75),
            fontSize: hero ? 44 : 14,
            fontWeight: hero ? FontWeight.w800 : FontWeight.w500,
            height: 1.05,
          ),
        ),
      ],
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.fraction,
    required this.color,
    required this.label,
    required this.fg,
  });
  final double fraction;
  final Color color;
  final String label;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: CustomPaint(
        painter: _RingPainter(fraction, color, fg.withValues(alpha: 0.15)),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color, this.track);
  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect.deflate(8),
      0,
      math.pi * 2,
      false,
      stroke..color = track,
    );
    canvas.drawArc(
      rect.deflate(8),
      -math.pi / 2,
      math.pi * 2 * fraction.clamp(0, 1),
      false,
      stroke..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color;
}
