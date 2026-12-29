import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../../../core/weather/open_meteo_weather_service.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

/// The event to show as "next": what is on now or coming up, with timed
/// events today ahead of all-day ones.
DeviceCalendarEvent? nextCalendarEvent(
  List<DeviceCalendarEvent> events,
  DateTime now,
) {
  final ahead = events.where((e) => e.end.isAfter(now)).toList();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  for (final e in ahead) {
    if (!e.allDay && e.start.isBefore(tomorrow)) return e;
  }
  return ahead.firstOrNull;
}

String eventTimeLabel(DeviceCalendarEvent e, DateTime now) {
  String clock(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
  if (!e.allDay && e.start.isBefore(now)) return 'Now, until ${clock(e.end)}';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(e.start.year, e.start.month, e.start.day);
  final time = e.allDay ? 'All day' : clock(e.start);
  if (!day.isAfter(today)) return time;
  // Rounded: a daylight-saving change makes a day 23 or 25 hours.
  final away = (day.difference(today).inHours / 24).round();
  final name = away == 1
      ? 'Tomorrow'
      : away < 7
      ? dayShort[day.weekday - 1]
      : '${day.day} ${monthLong[day.month - 1].substring(0, 3)}';
  return '$name, $time';
}

int _degrees(double celsius, bool fahrenheit) =>
    (fahrenheit ? celsius * 9 / 5 + 32 : celsius).round();

/// Date, the next event from the phone's calendar and the weather where
/// the phone is. [events] is null until the calendar is connected.
Widget todayGlanceFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required DetailedWeatherReading? weather,
  required bool locationOn,
  required VoidCallback onConnectCalendar,
  required VoidCallback onConnectLocation,
}) {
  final event = events == null ? null : nextCalendarEvent(events, now);
  final fahrenheit = cStr(c, 'unit', 'C').toUpperCase() == 'F';

  Widget eventBlock(double titleSize) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: events == null
        ? [
            Text('Next event', style: faceStyle(muted, 12)),
            _InlineConnect(
              label: 'Connect calendar',
              color: fg,
              onTap: onConnectCalendar,
            ),
          ]
        : [
            Text('Next event', style: faceStyle(muted, 12)),
            const SizedBox(height: 2),
            Text(
              event?.title ?? 'Nothing coming up',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, titleSize, FontWeight.w800),
            ),
            if (event != null)
              Text(
                eventTimeLabel(event, now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(muted, 12),
              ),
          ],
  );

  if (size == '2x2') {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${dayShort[now.weekday - 1].toUpperCase()} ${now.day}',
                style: faceStyle(accentInk(accent, fg), 13, FontWeight.w800),
              ),
            ),
            if (weather != null) ...[
              Icon(
                weatherConditionIcon(weather.condition, isDay: weather.isDay),
                color: accent,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                '${_degrees(weather.temperatureC, fahrenheit)}°',
                style: faceStyle(fg, 15, FontWeight.w800),
              ),
            ],
          ],
        ),
        eventBlock(15),
      ],
    );
  }

  return Row(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 104),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dayShort[now.weekday - 1].toUpperCase(),
                style: faceStyle(accentInk(accent, fg), 13, FontWeight.w800),
              ),
              Text(
                '${now.day}',
                style: faceStyle(fg, 56, FontWeight.w800, const [
                  FontFeature.tabularFigures(),
                ]),
              ),
              Text(monthLong[now.month - 1], style: faceStyle(muted, 12)),
            ],
          ),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Align(alignment: Alignment.centerLeft, child: eventBlock(16)),
      ),
      const SizedBox(width: 8),
      if (weather != null)
        Container(
          width: 88,
          height: 88,
          padding: const EdgeInsets.all(16),
          decoration: cookieShape(accent.withValues(alpha: 0.24)),
          child: FittedBox(
            child: Column(
              children: [
                Icon(
                  weatherConditionIcon(weather.condition, isDay: weather.isDay),
                  color: fg,
                  size: 20,
                  semanticLabel: weather.condition,
                ),
                Text(
                  '${_degrees(weather.temperatureC, fahrenheit)}°',
                  style: faceStyle(fg, 24, FontWeight.w800, const [
                    FontFeature.tabularFigures(),
                  ]),
                ),
              ],
            ),
          ),
        )
      else if (!locationOn)
        IconButton(
          icon: Icon(Icons.location_on_outlined, color: muted),
          tooltip: 'Add local weather',
          onPressed: onConnectLocation,
        ),
    ],
  );
}

class _InlineConnect extends StatelessWidget {
  const _InlineConnect({
    required this.label,
    required this.color,
    required this.onTap,
  });
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(
      foregroundColor: color,
      padding: const EdgeInsets.only(right: 8),
      minimumSize: const Size(0, 44),
      alignment: Alignment.centerLeft,
    ),
    icon: const Icon(Icons.add_link, size: 18),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    onPressed: onTap,
  );
}

/// Live weather. [reading] is null while there is nothing to show;
/// [loading] and [locationOn] say why.
Widget weatherNowFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size, {
  required DetailedWeatherReading? reading,
  required bool loading,
  required bool locationOn,
  required VoidCallback onConnectLocation,
  required VoidCallback onRetry,
}) {
  final here = cStr(c, 'place').isEmpty;
  if (reading == null) {
    final needsLocation = here && !locationOn;
    return ConnectFace(
      icon: needsLocation ? Icons.my_location : Icons.cloud_outlined,
      title: loading
          ? 'Getting the weather'
          : needsLocation
          ? 'Weather where you are'
          : 'No weather right now',
      body: loading
          ? 'One moment.'
          : needsLocation
          ? 'Uses your approximate location. Forecast by Open-Meteo.'
          : here
          ? 'Check that location and internet are on.'
          : 'Check your internet connection.',
      action: loading
          ? null
          : needsLocation
          ? 'Use location'
          : 'Try again',
      onAction: needsLocation ? onConnectLocation : onRetry,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }

  final fahrenheit = cStr(c, 'unit', 'C').toUpperCase() == 'F';
  String deg(double celsius) => '${_degrees(celsius, fahrenheit)}°';
  final unit = fahrenheit ? 'F' : 'C';
  final temp = deg(reading.temperatureC);
  final condition = reading.condition;
  final city = reading.place ?? 'Current location';
  final icon = weatherConditionIcon(condition, isDay: reading.isDay);
  final range = 'H ${deg(reading.highC)}  L ${deg(reading.lowC)}';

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
          '$temp$unit',
          style: faceStyle(fg, 40, FontWeight.w800, const [
            FontFeature.tabularFigures(),
          ]),
        ),
        Text(
          condition,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(fg, 13, FontWeight.w800),
        ),
        Text(
          range,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(muted, 12),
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
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: size == '4x4' ? 170 : 130),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                temp,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: size == '4x4' ? 80 : 56,
                  height: 0.9,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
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
                    '$city  $range',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(muted, 12),
                  ),
                ],
              ),
            ),
          ),
          Icon(icon, color: accent, size: 40),
        ],
      ),
      if (reading.hourly.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final slot in reading.hourly.take(5))
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Text(slot.split('|').first, style: faceStyle(fg, 11)),
                        const SizedBox(height: 5),
                        Text(
                          deg(double.tryParse(slot.split('|').last) ?? 0),
                          style: faceStyle(fg, 15, FontWeight.w800, const [
                            FontFeature.tabularFigures(),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (size == '4x4') ...[
        const SizedBox(height: 12),
        SampleFootnote(
          'Open-Meteo, updated '
          '${two(reading.fetchedAt.hour)}:${two(reading.fetchedAt.minute)}',
          color: muted,
        ),
      ],
    ],
  );
}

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
      fontFamily: 'serif',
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
                color: accentInk(accent, fg),
                fontSize: 48,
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
              icon: Icon(Icons.refresh, color: muted, size: 20),
              tooltip: 'Next quote',
              visualDensity: VisualDensity.compact,
              onPressed: () => update({'index': offset + 1}),
            ),
          ],
        ),
    ],
  );
}

/// Sunrise, sunset and moon phase, all worked out on the phone.
/// [place] is null until there is a location to work from.
Widget sunMoonFace(
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime deviceNow, {
  required ({double lat, double lon, double tz, String name})? place,
  required bool locationOn,
  required VoidCallback onConnectLocation,
  required VoidCallback onRetry,
}) {
  final phase = moonPhase(deviceNow);
  if (place == null) {
    return ConnectFace(
      icon: Icons.wb_twilight,
      title: locationOn ? 'Finding where you are' : 'Sunrise and sunset',
      body: locationOn
          ? 'Check that location is turned on.'
          : 'Needs your approximate location. Tonight: '
                '${phase.name.toLowerCase()}.',
      action: locationOn ? 'Try again' : 'Use location',
      onAction: locationOn ? onRetry : onConnectLocation,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }
  // The place's own clock, so a far-away city reads correctly.
  final shifted = deviceNow.toUtc().add(
    Duration(minutes: (place.tz * 60).round()),
  );
  final now = DateTime(
    shifted.year,
    shifted.month,
    shifted.day,
    shifted.hour,
    shifted.minute,
  );
  final times = calculateSolarTimes(now, place.lat, place.lon, place.tz);
  final sunrise = times.sunrise;
  final sunset = times.sunset;
  double hours(String s) {
    final parts = s.split(':');
    return int.parse(parts[0]) + int.parse(parts[1]) / 60;
  }

  final rise = hours(sunrise);
  final set = hours(sunset);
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
                Text(nextEvent, style: faceStyle(muted, 12)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: size == '4x4' ? 130 : 58,
        width: double.infinity,
        child: CustomPaint(
          painter: _ArcPainter(
            accent,
            fg.withValues(alpha: 0.25),
            progress,
            up: hour >= rise && hour <= set,
          ),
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
        SampleFootnote(place.name, color: muted),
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
  _ArcPainter(this.accent, this.track, this.progress, {required this.up});
  final Color accent;
  final Color track;
  final double progress;

  /// After dark there is no sun to draw on the arc.
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    // Room for the sun at both ends; it rides the arc itself, which is
    // an ellipse, so each axis has its own radius.
    final rect = Rect.fromLTWH(10, 10, size.width - 20, (size.height - 10) * 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, math.pi, math.pi, false, paint);
    paint.color = accent;
    if (up) canvas.drawArc(rect, math.pi, math.pi * progress, false, paint);
    final angle = math.pi + math.pi * progress;
    final center = rect.center;
    final dot = Offset(
      center.dx + rect.width / 2 * math.cos(angle),
      center.dy + rect.height / 2 * math.sin(angle),
    );
    if (!up) return;
    canvas.drawCircle(dot, 9, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) =>
      old.accent != accent ||
      old.track != track ||
      old.progress != progress ||
      old.up != up;
}
