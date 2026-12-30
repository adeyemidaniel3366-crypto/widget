import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../../../core/weather/open_meteo_weather_service.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

// Clock, date and weather widgets, as TimeWidgets.kt draws them.

String _clock24(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
String _hour12(DateTime t) => '${t.hour % 12 == 0 ? 12 : t.hour % 12}';
String _half(DateTime t) => t.hour < 12 ? 'AM' : 'PM';

/// ISO week of the year.
int weekOfYear(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  return thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
}

Widget stackedClockFace(Face f, DateTime now) {
  final hour24 = cBool(f.content, 'hour24', true);
  final hour = hour24 ? two(now.hour) : _hour12(now);
  final day = '${dayShort[now.weekday - 1]} ${now.day}';
  final date = f.wide ? '$day ${monthShort(now)}' : day;
  return Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Line(
                    hour24 ? date : '$date · ${_half(now)}',
                    f.ink,
                    13,
                    clock: true,
                  ),
                ),
                if (cBool(f.content, 'showWeek') && f.wide)
                  Line('  W${weekOfYear(now)}', f.muted, 13),
              ],
            ),
          ),
          if (cBool(f.content, 'showSeconds', true))
            Line(two(now.second), f.muted, 13, clock: true),
        ],
      ),
      if (f.wide)
        Expanded(child: FillText('$hour:${two(now.minute)}', f.fg))
      else ...[
        Expanded(child: FillText(hour, f.fg)),
        Expanded(child: FillText(two(now.minute), f.ink)),
      ],
    ],
  );
}

/// How far [there] is from [now] on the clock, e.g. "5h 30m behind".
String cityDifference(DateTime there, DateTime now) {
  int minutes(DateTime d) =>
      DateTime.utc(
        d.year,
        d.month,
        d.day,
        d.hour,
        d.minute,
      ).millisecondsSinceEpoch ~/
      60000;
  final diff = minutes(there) - minutes(now);
  if (diff == 0) return 'Same time';
  final m = diff.abs() % 60;
  final away = '${diff.abs() ~/ 60}h${m == 0 ? '' : ' ${m}m'}';
  return '$away ${diff > 0 ? 'ahead' : 'behind'}';
}

Widget worldClockFace(
  Face f,
  DateTime now, {
  required Map<String, int> zoneOffsets,
}) {
  final known = cStrings(f.content, 'cities').where(kCityZones.containsKey);
  final cities = known.isEmpty ? const ['Lagos', 'London', 'Tokyo'] : known;
  final hour24 = cBool(f.content, 'hour24', true);
  Widget row(String city) {
    final there = cityTime(city, now.toUtc(), zoneOffsets);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Line(city, f.fg, f.wide ? 15 : 12),
                if (f.wide) Line(cityDifference(there, now), f.muted, 11),
              ],
            ),
          ),
          // Leaves the city some room when text is very large.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: f.wide ? 220 : 100),
            child: Line(
              hour24
                  ? _clock24(there)
                  : '${_hour12(there)}:${two(there.minute)} ${_half(there)}',
              f.ink,
              f.wide ? 22 : 15,
              clock: true,
            ),
          ),
        ],
      ),
    );
  }

  return FillColumn(
    children: [for (final city in cities.take(f.tall ? 6 : 3)) row(city)],
  );
}

/// Events still to come in the next two weeks, soonest first.
List<DeviceCalendarEvent> upcomingEvents(
  List<DeviceCalendarEvent> events,
  DateTime now,
) {
  final until = DateTime(now.year, now.month, now.day + 14);
  return [
    for (final e in events)
      if (e.end.isAfter(now) && e.start.isBefore(until)) e,
  ];
}

/// What is on now or next, timed events today before all-day ones.
DeviceCalendarEvent? nextCalendarEvent(
  List<DeviceCalendarEvent> events,
  DateTime now,
) {
  final ahead = upcomingEvents(events, now);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  for (final e in ahead) {
    if (!e.allDay && e.start.isBefore(tomorrow)) return e;
  }
  return ahead.firstOrNull;
}

String eventTimeLabel(DeviceCalendarEvent e, DateTime now) {
  if (!e.allDay && e.start.isBefore(now)) {
    return 'Now, until ${_clock24(e.end)}';
  }
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(e.start.year, e.start.month, e.start.day);
  final time = e.allDay ? 'All day' : _clock24(e.start);
  if (!day.isAfter(today)) return time;
  // Rounded: a daylight-saving change makes a day 23 or 25 hours.
  final away = (day.difference(today).inHours / 24).round();
  final name = away == 1
      ? 'Tomorrow'
      : away < 7
      ? dayShort[day.weekday - 1]
      : '${day.day} ${monthShort(day)}';
  return '$name, $time';
}

String _degrees(Face f, double celsius) {
  final fahrenheit = cStr(f.content, 'unit', 'C').toUpperCase() == 'F';
  return '${(fahrenheit ? celsius * 9 / 5 + 32 : celsius).round()}°';
}

/// The six pictures the home screen has for the weather.
IconData weatherIcon(String condition, {bool isDay = true}) =>
    switch (condition) {
      'Clear sky' ||
      'Partly cloudy' => isDay ? Icons.wb_sunny : Icons.nights_stay,
      'Drizzle' || 'Rain' => Icons.water_drop,
      'Snow' => Icons.ac_unit,
      'Thunderstorm' => Icons.thunderstorm,
      _ => Icons.cloud,
    };

/// Date, the next event from the phone's calendar and the weather where
/// the phone is. [events] is null until the calendar is connected.
Widget todayGlanceFace(
  Face f,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required DetailedWeatherReading? weather,
  required VoidCallback onConnectCalendar,
}) {
  final event = events == null ? null : nextCalendarEvent(events, now);
  final next = Tappable(
    onTap: events == null ? onConnectCalendar : null,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Line('Next event', f.muted, 12),
        Line(
          events == null
              ? 'Tap to connect your calendar'
              : event?.title ?? 'Nothing coming up',
          f.fg,
          events == null ? 13 : 15,
          maxLines: 2,
        ),
        if (event != null) Line(eventTimeLabel(event, now), f.muted, 12),
      ],
    ),
  );
  if (!f.wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Line(
                '${dayShort[now.weekday - 1]} ${now.day}',
                f.ink,
                14,
                clock: true,
              ),
            ),
            if (weather != null)
              Line(_degrees(f, weather.temperatureC), f.fg, 15),
          ],
        ),
        Expanded(
          child: Fill(alignment: Alignment.bottomLeft, child: next),
        ),
      ],
    );
  }
  return Fill(
    child: Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Line(dayShort[now.weekday - 1], f.ink, 13, clock: true),
            Line('${now.day}', f.fg, 46, clock: true),
            Line(monthLong[now.month - 1], f.muted, 12, clock: true),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(child: next),
        if (weather != null)
          Column(
            children: [
              Icon(
                weatherIcon(weather.condition, isDay: weather.isDay),
                size: 26,
                color: f.accent,
                semanticLabel: weather.condition,
              ),
              Line(_degrees(f, weather.temperatureC), f.fg, 22),
            ],
          ),
      ],
    ),
  );
}

Widget _eventRow(Face f, DeviceCalendarEvent event, DateTime now) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(
    children: [
      Container(
        width: 4,
        height: 28,
        decoration: BoxDecoration(
          color: f.accent,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Line(event.title, f.fg, 14),
            Line(eventTimeLabel(event, now), f.muted, 11),
          ],
        ),
      ),
    ],
  ),
);

/// The next events from the phone's calendar.
Widget agendaFace(
  Face f,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required VoidCallback onConnect,
}) {
  if (events == null) {
    return Prompt(
      f,
      Icons.event,
      'Your agenda',
      'Tap to connect your calendar.',
      onTap: onConnect,
    );
  }
  final ahead = upcomingEvents(events, now);
  if (ahead.isEmpty) {
    return Prompt(
      f,
      Icons.event,
      'Nothing coming up',
      'The next two weeks are clear.',
    );
  }
  return FillColumn(
    alignment: Alignment.topLeft,
    children: [
      Line(
        f.wide
            ? '${dayLong[now.weekday - 1]} ${now.day} ${monthLong[now.month - 1]}'
            : '${dayShort[now.weekday - 1]} ${now.day}',
        f.ink,
        13,
        clock: true,
      ),
      const SizedBox(height: 4),
      for (final event in ahead.take(f.tall ? 6 : 2)) _eventRow(f, event, now),
    ],
  );
}

Widget monthCalendarFace(
  Face f,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required VoidCallback onConnectCalendar,
}) {
  if (!f.tall) {
    final ahead = events == null ? null : upcomingEvents(events, now);
    return Fill(
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: f.wide ? 160 : 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Line(dayLong[now.weekday - 1], f.ink, 13, clock: true),
                Line('${now.day}', f.fg, 48, clock: true),
                Line(monthLong[now.month - 1], f.muted, 13, clock: true),
              ],
            ),
          ),
          if (f.wide) ...[
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ahead == null)
                    Tappable(
                      onTap: onConnectCalendar,
                      child: Line(
                        'Tap to connect your calendar',
                        f.muted,
                        12,
                        maxLines: 2,
                      ),
                    )
                  else if (ahead.isEmpty)
                    Line('Nothing coming up', f.muted, 13)
                  else
                    for (final event in ahead.take(2)) _eventRow(f, event, now),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  final lead = DateTime(now.year, now.month).weekday - 1;
  final days = DateTime(now.year, now.month + 1, 0).day;
  final busy = <int>{};
  for (final e in events ?? const <DeviceCalendarEvent>[]) {
    // The end is exclusive: midnight belongs to the day before.
    final last = e.end.isAfter(e.start)
        ? e.end.subtract(const Duration(milliseconds: 1))
        : e.start;
    for (var d = 1; d <= days; d++) {
      final from = DateTime(now.year, now.month, d);
      final to = DateTime(now.year, now.month, d + 1);
      if (e.start.isBefore(to) && !last.isBefore(from)) busy.add(d);
    }
  }
  Widget day(int number) {
    final today = number == now.day;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: today ? f.accent : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Line('$number', today ? f.onAccent : f.fg, 12),
            if (busy.contains(number))
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: today ? f.onAccent : f.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Line('${monthLong[now.month - 1]} ${now.year}', f.fg, 15, clock: true),
      const SizedBox(height: 4),
      Row(
        children: [
          for (final name in dayLong)
            Expanded(
              child: Line(name[0], f.muted, 11, align: TextAlign.center),
            ),
        ],
      ),
      for (var first = 1 - lead; first <= days; first += 7)
        Expanded(
          child: Row(
            children: [
              for (var number = first; number < first + 7; number++)
                Expanded(
                  child: Center(
                    child: number >= 1 && number <= days ? day(number) : null,
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

/// Why a place-based widget has nothing to show, and what to do.
Widget _noPlace(
  Face f,
  String title, {
  required bool locationOn,
  required VoidCallback onConnect,
  required VoidCallback onRetry,
}) => cStr(f.content, 'place').trim().isEmpty && !locationOn
    ? Prompt(
        f,
        Icons.location_on,
        title,
        'Tap to use your location or pick a city.',
        onTap: onConnect,
      )
    : Prompt(
        f,
        Icons.cloud,
        'No forecast yet',
        'It appears here once the phone is online.',
        onTap: onRetry,
      );

Widget weatherNowFace(
  Face f, {
  required DetailedWeatherReading? reading,
  required bool loading,
  required bool locationOn,
  required VoidCallback onConnectLocation,
  required VoidCallback onRetry,
}) {
  if (reading == null) {
    if (loading) return const SizedBox.expand();
    return _noPlace(
      f,
      'Weather where you are',
      locationOn: locationOn,
      onConnect: onConnectLocation,
      onRetry: onRetry,
    );
  }
  final place = reading.place ?? '';
  final hours = [
    for (final h in reading.hourly.map((h) => h.split('|')))
      if (h.length > 1 && double.tryParse(h[1]) != null)
        (h[0], double.parse(h[1])),
  ];
  return FillColumn(
    children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Line(place.isEmpty ? 'Current location' : place, f.muted, 12),
                Line(_degrees(f, reading.temperatureC), f.fg, 38),
                Line(reading.condition, f.fg, 13),
                Line(
                  '↑${_degrees(f, reading.highC)}  ↓${_degrees(f, reading.lowC)}',
                  f.muted,
                  12,
                ),
              ],
            ),
          ),
          Icon(
            weatherIcon(reading.condition, isDay: reading.isDay),
            size: f.wide ? 52 : 30,
            color: f.accent,
          ),
        ],
      ),
      if (f.tall) ...[
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (hour, temp) in hours)
              Expanded(
                child: Column(
                  children: [
                    Line(hour, f.muted, 11),
                    Line(_degrees(f, temp), f.fg, 15),
                  ],
                ),
              ),
          ],
        ),
      ],
    ],
  );
}

/// Sunrise, sunset and moon phase, all worked out on the phone.
Widget sunMoonFace(
  Face f,
  DateTime now, {
  required ({double lat, double lon, double tz, String name})? place,
  required bool locationOn,
  required VoidCallback onConnectLocation,
  required VoidCallback onRetry,
}) {
  if (place == null) {
    return _noPlace(
      f,
      'Sunrise and sunset',
      locationOn: locationOn,
      onConnect: onConnectLocation,
      onRetry: onRetry,
    );
  }
  final there = now.toUtc().add(Duration(minutes: (place.tz * 60).round()));
  final sun = calculateSolarTimes(there, place.lat, place.lon, place.tz);
  Widget time(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Line(label, f.muted, 12), Line(value, f.fg, f.wide ? 26 : 18)],
    ),
  );
  return FillColumn(
    children: [
      Line(place.name, f.muted, 12),
      const SizedBox(height: 6),
      Row(children: [time('Sunrise', sun.sunrise), time('Sunset', sun.sunset)]),
      const SizedBox(height: 8),
      Row(
        children: [
          Icon(Icons.nights_stay, size: 18, color: f.accent),
          const SizedBox(width: 6),
          Flexible(child: Line(moonPhase(now).name, f.fg, 13)),
        ],
      ),
    ],
  );
}

/// How much of the year, month and week has passed.
Widget yearProgressFace(Face f, DateTime now) {
  final p = yearProgress(now);
  final left = p.daysLeft == 1 ? '1 day left' : '${p.daysLeft} days left';
  if (!f.wide) {
    return FillColumn(
      alignment: Alignment.center,
      centred: true,
      children: [
        Ring(
          f,
          p.year,
          74,
          child: Line('${(p.year * 100).floor()}%', f.fg, 17),
        ),
        const SizedBox(height: 4),
        Line(left, f.muted, 12),
      ],
    );
  }
  Widget bar(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 48, child: Line(label, f.muted, 12)),
        Expanded(child: FaceBar(f, value)),
        SizedBox(
          width: 40,
          child: Line(
            '${(value * 100).floor()}%',
            f.fg,
            12,
            align: TextAlign.end,
          ),
        ),
      ],
    ),
  );
  return FillColumn(
    children: [
      Row(
        children: [
          Expanded(child: Line('${now.year}', f.fg, 22)),
          Line(left, f.muted, 12),
        ],
      ),
      const SizedBox(height: 6),
      bar('Year', p.year),
      bar('Month', p.month),
      bar('Week', p.week),
    ],
  );
}
