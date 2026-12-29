import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

Widget todayGlanceFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now, {
  DeviceCalendarEvent? calendarEvent,
}) {
  final event = calendarEvent?.title ?? cStr(c, 'event', 'Nothing planned');
  final eventTime = calendarEvent != null
      ? (calendarEvent.allDay
            ? 'All day'
            : '${two(calendarEvent.start.hour)}:${two(calendarEvent.start.minute)}')
      : cStr(c, 'eventTime');
  final temp = cStr(c, 'temp', '—');
  final sourceLabel = calendarEvent != null
      ? 'Device calendar'
      : 'You set this';

  if (size == '2x2') {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${dayShort[now.weekday - 1].toUpperCase()} ${now.day}',
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                fontSize: 12,
              ),
            ),
            Row(
              children: [
                Icon(Icons.wb_sunny_outlined, color: accent, size: 16),
                const SizedBox(width: 4),
                Text('$temp°', style: faceStyle(fg, 15, FontWeight.w800)),
              ],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Next', style: faceStyle(muted, 11)),
            Text(
              event.isEmpty ? 'Nothing planned' : event,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 15, FontWeight.w800),
            ),
            if (eventTime.isNotEmpty)
              Text(eventTime, style: faceStyle(muted, 12)),
          ],
        ),
        SampleFootnote(sourceLabel, color: muted),
      ],
    );
  }

  return Row(
    children: [
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dayShort[now.weekday - 1].toUpperCase(),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              fontSize: 12,
            ),
          ),
          Text(
            '${now.day}',
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 40,
              height: 1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(monthLong[now.month - 1], style: faceStyle(muted, 12)),
        ],
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Next', style: faceStyle(muted, 12)),
            Text(
              event.isEmpty ? 'Nothing planned' : event,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 16, FontWeight.w800),
            ),
            if (eventTime.isNotEmpty)
              Text(eventTime, style: faceStyle(muted, 13)),
          ],
        ),
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wb_sunny_outlined, color: accent, size: 22),
          Text(
            '$temp°',
            style: faceStyle(fg, 22, FontWeight.w800, const [
              FontFeature.tabularFigures(),
            ]),
          ),
          SampleFootnote(sourceLabel, color: muted),
        ],
      ),
    ],
  );
}

Widget weatherNowFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
) {
  final unit = cStr(c, 'unit', 'C').toUpperCase() == 'F' ? 'F' : 'C';
  final temp = cStr(c, 'temp', '—');
  final condition = cStr(c, 'condition');
  final city = cStr(c, 'city');
  final high = cStr(c, 'high', '—');
  final low = cStr(c, 'low', '—');
  final hourly = cStrings(c, 'hourly');
  final icon = weatherConditionIcon(condition);
  final isLive = cStr(c, 'source') == 'open-meteo';
  final sourceLabel = isLive ? 'Open-Meteo' : 'Entered by you';

  if (size == '2x2') {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                city,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(muted, 12, FontWeight.w800),
              ),
            ),
            Icon(icon, color: accent, size: 22),
          ],
        ),
        Text(
          '$temp°$unit',
          style: faceStyle(fg, 40, FontWeight.w800, const [
            FontFeature.tabularFigures(),
          ]),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              condition,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 13, FontWeight.w800),
            ),
            SampleFootnote(sourceLabel, color: muted),
          ],
        ),
      ],
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '$temp°',
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 48,
              height: 0.9,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 2),
            child: Text(unit, style: faceStyle(muted, 16, FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    condition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 14, FontWeight.w800),
                  ),
                  Text(
                    isLive ? '$city · Open-Meteo' : '$city · entered by you',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(muted, 12),
                  ),
                ],
              ),
            ),
          ),
          Icon(icon, color: accent, size: 28),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          _weatherStat('High', '$high°$unit', fg, muted),
          _weatherStat('Low', '$low°$unit', fg, muted),
          _weatherStat('Now', '$temp°$unit', fg, muted),
        ],
      ),
      if (size == '4x4' && hourly.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final slot in hourly.take(5))
                Builder(
                  builder: (context) {
                    final parts = slot.split('|');
                    final label = parts.first.trim();
                    final t = parts.length > 1 ? parts[1].trim() : '—';
                    return Column(
                      children: [
                        Text(label, style: faceStyle(muted, 10)),
                        const SizedBox(height: 4),
                        Icon(icon, size: 16, color: accent),
                        const SizedBox(height: 4),
                        Text('$t°', style: faceStyle(fg, 13, FontWeight.w800)),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    ],
  );
}

Widget _weatherStat(String label, String value, Color fg, Color muted) =>
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: faceStyle(muted, 11)),
          Text(
            value,
            style: faceStyle(fg, 16, FontWeight.w800, const [
              FontFeature.tabularFigures(),
            ]),
          ),
        ],
      ),
    );

Widget dailyQuoteFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
  DateTime now,
) {
  final custom = cStr(c, 'quote').trim();
  final (quote, author) = dailyQuoteFor(c, now);
  final styleKey = cStr(c, 'style', 'serif');
  final offset = cNum(c, 'index').toInt();

  final quoteStyle = switch (styleKey) {
    'mono' => TextStyle(
      color: fg,
      fontSize: size == '4x4' ? 20 : 17,
      fontWeight: FontWeight.w700,
      height: 1.25,
      fontFamily: 'monospace',
    ),
    'sans' => TextStyle(
      color: fg,
      fontSize: size == '4x4' ? 22 : 19,
      fontWeight: FontWeight.w800,
      height: 1.15,
    ),
    _ => TextStyle(
      color: fg,
      fontSize: size == '4x4' ? 23 : 20,
      fontWeight: FontWeight.w700,
      height: 1.15,
      fontStyle: FontStyle.italic,
    ),
  };

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '“',
              style: TextStyle(
                color: accent.withValues(alpha: 0.65),
                fontSize: 32,
                height: 0.6,
                fontWeight: FontWeight.w800,
              ),
            ),
            Flexible(
              child: Text(
                quote,
                overflow: TextOverflow.ellipsis,
                maxLines: size == '4x4' ? 7 : 4,
                style: quoteStyle,
              ),
            ),
            const SizedBox(height: 6),
            Text('— $author', style: faceStyle(muted, 12)),
          ],
        ),
      ),
      if (custom.isEmpty)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: SampleFootnote('Quote of the day', color: muted)),
            IconButton(
              icon: Icon(Icons.refresh, color: accent, size: 20),
              tooltip: 'Next quote',
              visualDensity: VisualDensity.compact,
              onPressed: () => update({'index': offset + 1}),
            ),
          ],
        ),
    ],
  );
}

Widget sunMoonFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now,
) {
  final phase = moonPhase(now);
  double parseTime(String s, double fallback) {
    final parts = s.split(':');
    if (parts.length != 2) return fallback;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return fallback;
    return h + m / 60;
  }

  final sunrise = cStr(c, 'sunrise', '06:24');
  final sunset = cStr(c, 'sunset', '18:41');
  final rise = parseTime(sunrise, 6.4);
  final set = parseTime(sunset, 18.68);
  final hour = now.hour + now.minute / 60;
  final progress = set > rise
      ? ((hour - rise) / (set - rise)).clamp(0.0, 1.0)
      : 0.5;
  final nextEvent = nextSolarEvent(sunrise, sunset, now);

  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          _MoonDisc(fraction: phase.fraction, fg: fg, accent: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${phase.name} · ${(phase.illumination * 100).round()}% lit',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: faceStyle(fg, 13, FontWeight.w800),
                ),
                Text(nextEvent, style: faceStyle(accent, 11)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: size == '4x4' ? 84 : 48,
        width: double.infinity,
        child: CustomPaint(
          painter: _ArcPainter(accent, fg.withValues(alpha: 0.2), progress),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              size == '2x2' ? sunrise : 'Rise $sunrise',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 12, FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              size == '2x2' ? sunset : 'Set $sunset',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 12, FontWeight.w800),
            ),
          ),
        ],
      ),
      if (size == '4x4') ...[
        const SizedBox(height: 8),
        SampleFootnote(
          'Sunrise & sunset entered by you · Moon calculated from date',
          color: muted,
        ),
      ],
    ],
  );
}

class _MoonDisc extends StatelessWidget {
  const _MoonDisc({
    required this.fraction,
    required this.fg,
    required this.accent,
  });
  final double fraction;
  final Color fg;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    height: 24,
    child: CustomPaint(
      painter: _MoonPainter(fraction, accent, fg.withValues(alpha: 0.16)),
    ),
  );
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.fraction, this.litColor, this.darkColor);
  final double fraction;
  final Color litColor;
  final Color darkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2;
    canvas.drawCircle(center, r, Paint()..color = darkColor);

    final illumination = (1 - math.cos(2 * math.pi * fraction)) / 2;
    if (illumination <= 0.02) return;
    if (illumination >= 0.98) {
      canvas.drawCircle(center, r, Paint()..color = litColor);
      return;
    }

    final waxing = fraction < 0.5;
    final rect = Rect.fromCircle(center: center, radius: r);
    final path = Path()
      ..arcTo(rect, waxing ? -math.pi / 2 : math.pi / 2, math.pi, false);
    final innerWidth = r * (1 - 2 * illumination).abs();
    final innerRect = Rect.fromCenter(
      center: center,
      width: innerWidth * 2,
      height: r * 2,
    );
    final bulgeLit = illumination > 0.5;
    path.arcTo(
      innerRect,
      waxing ? math.pi / 2 : -math.pi / 2,
      (bulgeLit == waxing) ? -math.pi : math.pi,
      false,
    );
    path.close();
    canvas.drawPath(path, Paint()..color = litColor);
  }

  @override
  bool shouldRepaint(covariant _MoonPainter old) =>
      old.fraction != fraction ||
      old.litColor != litColor ||
      old.darkColor != darkColor;
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.accent, this.track, this.progress);
  final Color accent;
  final Color track;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 8, size.width, size.height * 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, math.pi, math.pi, false, paint);
    paint.color = accent;
    canvas.drawArc(rect, math.pi, math.pi * progress, false, paint);
    final angle = math.pi + math.pi * progress;
    final center = rect.center;
    final radius = rect.width / 2;
    final dot = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawCircle(dot, 6, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) =>
      old.accent != accent || old.progress != progress;
}
