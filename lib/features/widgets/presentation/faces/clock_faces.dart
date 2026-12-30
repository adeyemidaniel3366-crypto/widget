import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';
import 'glance_faces.dart' show eventTimeLabel;
import 'sky.dart';

int _isoWeekNumber(DateTime date) {
  final thursday = date.add(Duration(days: 4 - date.weekday));
  final jan1 = DateTime(thursday.year);
  return ((thursday.difference(jan1).inDays) / 7).floor() + 1;
}

Widget stackedClockFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now,
) {
  final hour24 = cBool(c, 'hour24', true);
  final showSec = cBool(c, 'showSeconds', true);
  final showWeek = cBool(c, 'showWeek');
  final hour = hour24 ? now.hour : (now.hour % 12 == 0 ? 12 : now.hour % 12);
  final weekSuffix = showWeek ? ' · W${_isoWeekNumber(now)}' : '';
  final amPm = hour24 ? '' : (now.hour < 12 ? ' · AM' : ' · PM');
  final dateLine =
      '${dayShort[now.weekday - 1]} ${now.day} '
      '${monthLong[now.month - 1].substring(0, 3)}$weekSuffix$amPm';

  TextStyle digits(Color color) => TextStyle(
    color: color,
    fontWeight: FontWeight.w800,
    fontSize: 96,
    height: 0.95,
    letterSpacing: -2,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  final time = size == '2x2'
      ? Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(two(hour), style: digits(fg)),
            Text(two(now.minute), style: digits(accentInk(accent, fg))),
          ],
        )
      : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(two(hour), style: digits(fg)),
            Text(':', style: digits(muted)),
            Text(two(now.minute), style: digits(fg)),
          ],
        );
  final seconds = Text(
    two(now.second),
    style: faceStyle(muted, 16, FontWeight.w800, const [
      FontFeature.tabularFigures(),
    ]),
  );

  // The time fills whatever the card gives it.
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FacePill(dateLine, fg: fg, tint: accent),
            ),
          ),
          if (showSec) ...[const SizedBox(width: 8), seconds],
        ],
      ),
      const SizedBox(height: 6),
      Expanded(
        child: SizedBox(
          width: double.infinity,
          child: FittedBox(child: time),
        ),
      ),
    ],
  );
}

Widget monthCalendarFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required VoidCallback onConnectCalendar,
}) {
  final first = DateTime(now.year, now.month);
  final lead = first.weekday - 1;
  final days = DateTime(now.year, now.month + 1, 0).day;
  final rows = ((lead + days) / 7).ceil();
  const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  final eventDays = <int>{};
  for (final e in events ?? const <DeviceCalendarEvent>[]) {
    // The end is exclusive: midnight belongs to the day before.
    final last = e.end.isAfter(e.start)
        ? e.end.subtract(const Duration(milliseconds: 1))
        : e.start;
    for (var d = 1; d <= days; d++) {
      final from = DateTime(now.year, now.month, d);
      final to = DateTime(now.year, now.month, d + 1);
      if (e.start.isBefore(to) && !last.isBefore(from)) eventDays.add(d);
    }
  }

  final grid = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '${monthLong[now.month - 1]} ${now.year}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 15, FontWeight.w800),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Row(
        children: [
          for (final l in labels)
            Expanded(
              child: Text(
                l,
                textAlign: TextAlign.center,
                style: faceStyle(muted, 10, FontWeight.w800),
              ),
            ),
        ],
      ),
      Expanded(
        child: Column(
          children: [
            for (var row = 0; row < rows; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: _calendarCell(
                          row * 7 + col - lead + 1,
                          days,
                          now.day,
                          eventDays,
                          fg,
                          accent,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );

  // What is coming up, soonest first.
  final upcoming = [
    for (final e in events ?? const <DeviceCalendarEvent>[])
      if (e.end.isAfter(now)) e,
  ];

  if (size != '4x4') {
    final next = upcoming.firstOrNull;
    // A whole month is unreadable at 2x2, so that size is today only.
    final today = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dayLong[now.weekday - 1],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(accentInk(accent, fg), 13, FontWeight.w800),
        ),
        Expanded(
          child: FittedBox(
            alignment: Alignment.centerLeft,
            child: Text(
              '${now.day}',
              style: faceStyle(fg, 72, FontWeight.w800).copyWith(height: 1),
            ),
          ),
        ),
        if (events == null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onConnectCalendar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Align(
                alignment: Alignment.centerLeft,
                heightFactor: 1,
                child: Text(
                  'Connect calendar',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: faceStyle(fg, 12, FontWeight.w800),
                ),
              ),
            ),
          )
        else ...[
          Text(
            next?.title ?? 'Nothing coming up',
            maxLines: next == null ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(fg, 12, FontWeight.w800),
          ),
          if (next != null)
            Text(
              eventTimeLabel(next, now),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 11),
            ),
        ],
      ],
    );
    if (size == '2x2') return today;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 5, child: today),
        const SizedBox(width: 12),
        Expanded(flex: 9, child: grid),
      ],
    );
  }

  // 4x4 shows the month grid plus what is coming up below.
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: grid),
      Divider(height: 12, color: fg.withValues(alpha: 0.12)),
      if (events == null)
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: fg,
            padding: const EdgeInsets.only(right: 8),
          ),
          icon: const Icon(Icons.add_link, size: 18),
          label: const Text('Connect calendar to see events'),
          onPressed: onConnectCalendar,
        )
      else if (upcoming.isEmpty)
        Text('Nothing coming up', style: faceStyle(muted, 12, FontWeight.w600))
      else
        for (final e in upcoming.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    e.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 13, FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                Text(eventTimeLabel(e, now), style: faceStyle(muted, 12)),
              ],
            ),
          ),
    ],
  );
}

Widget _calendarCell(
  int day,
  int days,
  int today,
  Set<int> eventDays,
  Color fg,
  Color accent,
) {
  if (day < 1 || day > days) return const SizedBox.shrink();
  final isToday = day == today;
  final hasEvent = eventDays.contains(day);
  return Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(color: accent, shape: BoxShape.circle)
                : null,
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 14,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                color: isToday ? onColor(accent) : fg,
              ),
            ),
          ),
          if (hasEvent && !isToday)
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
        ],
      ),
    ),
  );
}

/// How far [t] at another city is from the phone's own clock.
String cityDifference(DateTime t, DateTime now) {
  int minutes(DateTime d) =>
      DateTime.utc(
        d.year,
        d.month,
        d.day,
        d.hour,
        d.minute,
      ).millisecondsSinceEpoch ~/
      60000;
  final diff = minutes(t) - minutes(now);
  if (diff == 0) return 'Same time';
  final h = diff.abs() ~/ 60;
  final m = diff.abs() % 60;
  final away = '${diff > 0 ? '+' : '−'}${m == 0 ? '${h}h' : '$h:${two(m)}'}';
  if (t.day == now.day) return away;
  return '$away, ${diff > 0 ? 'tomorrow' : 'yesterday'}';
}

Widget worldClockFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now, {
  Map<String, int> zoneOffsets = const {},
  bool sky = false,
}) {
  final cities = cStrings(c, 'cities');
  final shown = (cities.isEmpty ? ['Lagos'] : cities)
      .take(size == '2x2' ? 2 : (size == '4x4' ? 6 : 3))
      .toList();
  final hour24 = cBool(c, 'hour24', true);

  String formatClock(DateTime t) {
    if (hour24) return '${two(t.hour)}:${two(t.minute)}';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${two(t.minute)} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  // Each city sits under its own sky: blue by day, dark by night.
  Widget tile(String city, {bool tall = false}) {
    final t = cityTime(city, now.toUtc(), zoneOffsets);
    final isDay = t.hour >= 6 && t.hour < 19;
    final ink = sky ? Sky.ink : fg;
    final soft = sky ? Sky.inkMuted : muted;
    final icon = Icon(
      isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round,
      size: 16,
      color: sky ? (isDay ? Sky.sun : Sky.inkMuted) : accentInk(accent, fg),
      semanticLabel: isDay ? 'Day' : 'Night',
    );
    final name = Text(
      city,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: faceStyle(ink, 13, FontWeight.w800),
    );
    // One line in every tile, so the times line up.
    final away = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        cityDifference(t, now),
        maxLines: 1,
        style: faceStyle(soft, 11, FontWeight.w600),
      ),
    );
    final clock = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        formatClock(t),
        style: faceStyle(ink, 26, FontWeight.w800, const [
          FontFeature.tabularFigures(),
        ]),
      ),
    );
    final radius = BorderRadius.circular(18);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: sky
          ? skyDecoration(Sky.at(t.hour + t.minute / 60), radius: radius)
          : BoxDecoration(
              color: fg.withValues(alpha: 0.08),
              borderRadius: radius,
            ),
      child: tall
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                icon,
                const Spacer(),
                clock,
                const SizedBox(height: 4),
                name,
                away,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      name,
                      Flexible(child: away),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Align(alignment: Alignment.centerRight, child: clock),
                ),
                if (size != '2x2' && shown.length <= 3) ...[
                  const SizedBox(width: 8),
                  icon,
                ],
              ],
            ),
    );
  }

  if (size == '4x2') {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, city) in shown.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: tile(city, tall: true)),
        ],
      ],
    );
  }
  // Four or more cities pair up so each tile stays readable.
  final perRow = shown.length > 3 ? 2 : 1;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < shown.length; i += perRow) ...[
        if (i > 0) const SizedBox(height: 8),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (j, city) in shown.skip(i).take(perRow).indexed) ...[
                if (j > 0) const SizedBox(width: 8),
                Expanded(child: tile(city)),
              ],
            ],
          ),
        ),
      ],
      if (zoneOffsets.isEmpty && size == '4x4') ...[
        const SizedBox(height: 6),
        SampleFootnote('Standard time, without daylight saving', color: muted),
      ],
    ],
  );
}

Widget countdownFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now,
) {
  final rawTarget =
      DateTime.tryParse(cStr(c, 'target')) ?? now.add(const Duration(days: 36));
  final repeatYearly = cBool(c, 'repeatYearly');
  final target = effectiveCountdownTarget(
    rawTarget,
    now,
    repeatYearly: repeatYearly,
  );
  final start = DateTime.tryParse(cStr(c, 'start'));
  final r = countdownRemaining(target, now);
  final title = cStr(c, 'title', 'Countdown');
  final date =
      '${target.day} ${monthLong[target.month - 1].substring(0, 3)} '
      '${target.year}${repeatYearly ? ' · Yearly' : ''}';

  // One big number in the largest unit that is not zero.
  String unit(int n, String name) => '$name${n == 1 ? '' : 's'} to go';
  final (hero, caption) = r.passed
      ? ('0', "It's here!")
      : r.days > 0
      ? ('${r.days}', unit(r.days, 'day'))
      : r.hours > 0
      ? ('${r.hours}', unit(r.hours, 'hour'))
      : ('${r.minutes}', unit(r.minutes, 'minute'));

  final number = FittedBox(
    alignment: Alignment.centerLeft,
    child: Text(
      hero,
      style: faceStyle(fg, 80, FontWeight.w800, const [
        FontFeature.tabularFigures(),
      ]).copyWith(height: 1, letterSpacing: -2),
    ),
  );
  final titleText = Text(
    title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: faceStyle(fg, size == '4x4' ? 20 : 15, FontWeight.w800),
  );
  final captionText = Text(
    caption,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: faceStyle(accentInk(accent, fg), 14, FontWeight.w800),
  );
  final dateText = Text(
    date,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: faceStyle(muted, 12, FontWeight.w600),
  );
  // Without a start date there is nothing to measure progress from.
  final bar = start == null && !r.passed
      ? null
      : FaceBar(
          value: countdownProgress(start, target, now),
          color: accent,
          fg: fg,
        );

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      titleText,
      if (size != '2x2') ...[const SizedBox(height: 3), dateText],
      if (size == '2x2') ...[
        Expanded(child: number),
        captionText,
      ] else
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: SizedBox(height: double.infinity, child: number),
              ),
              const SizedBox(width: 12),
              Flexible(child: captionText),
            ],
          ),
        ),
      if (size == '4x4' && r.days > 0) ...[
        Row(
          children: [
            _countBox('${r.hours}', 'HOURS', fg, accent, muted),
            const SizedBox(width: 8),
            _countBox('${r.minutes}', 'MINUTES', fg, accent, muted),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (bar != null) ...[const SizedBox(height: 8), bar],
    ],
  );
}

Widget _countBox(
  String value,
  String label,
  Color fg,
  Color accent,
  Color muted,
) => Expanded(
  child: Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      color: fg.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: faceStyle(fg, 22, FontWeight.w900, const [
            FontFeature.tabularFigures(),
          ]),
        ),
        const SizedBox(height: 2),
        Text(label, style: faceStyle(muted, 11, FontWeight.w800)),
      ],
    ),
  ),
);

/// The next events in a list. [events] is null until the calendar is
/// connected.
Widget agendaFace(
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now, {
  required List<DeviceCalendarEvent>? events,
  required VoidCallback onConnect,
}) {
  final upcoming = [
    for (final e in events ?? const <DeviceCalendarEvent>[])
      if (e.end.isAfter(now)) e,
  ];
  if (upcoming.isEmpty) {
    return ConnectFace(
      icon: Icons.event_note,
      title: events == null ? 'Your agenda' : 'Nothing coming up',
      body: events == null
          ? 'Connect your calendar to see what is next.'
          : 'New events show up here.',
      action: events == null ? 'Connect' : null,
      onAction: onConnect,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }
  return LayoutBuilder(
    builder: (context, box) {
      final row = MediaQuery.textScalerOf(context).scale(12) * 2.3 + 10;
      final shown = ((box.maxHeight - row * 0.6) / row).floor().clamp(1, 7);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            size == '2x2'
                ? '${dayShort[now.weekday - 1]} ${now.day}'
                : '${dayLong[now.weekday - 1]} ${now.day} ${monthLong[now.month - 1]}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(accentInk(accent, fg), 13, FontWeight.w800),
          ),
          for (final e in upcoming.take(shown))
            Expanded(
              child: Row(
                children: [
                  FractionallySizedBox(
                    heightFactor: 0.72,
                    child: SizedBox(
                      width: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: faceStyle(fg, 13, FontWeight.w800),
                        ),
                        Text(
                          eventTimeLabel(e, now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: faceStyle(muted, 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// How far the year, month and week have come.
Widget yearProgressFace(
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now,
) {
  final p = yearProgress(now);
  final left = p.daysLeft == 1 ? '1 day left' : '${p.daysLeft} days left';
  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: FittedBox(
            child: Ring(
              fraction: p.year,
              color: accent,
              track: accent.withValues(alpha: 0.24),
              label: '${(p.year * 100).floor()}%',
              fg: fg,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(left, maxLines: 1, style: faceStyle(muted, 12)),
      ],
    );
  }
  Widget bar(String label, double value) => Row(
    children: [
      SizedBox(
        width: 52,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(label, style: faceStyle(muted, 12)),
        ),
      ),
      Expanded(
        child: FaceBar(value: value, color: accent, fg: fg, height: 10),
      ),
      SizedBox(
        width: 44,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            '${(value * 100).floor()}%',
            style: faceStyle(fg, 12, FontWeight.w800),
          ),
        ),
      ),
    ],
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${now.year}',
                  style: faceStyle(fg, 40, FontWeight.w900),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(muted, 13),
              ),
            ),
          ],
        ),
      ),
      for (final (label, value) in [
        ('Year', p.year),
        ('Month', p.month),
        ('Week', p.week),
      ])
        Expanded(child: bar(label, value)),
    ],
  );
}
