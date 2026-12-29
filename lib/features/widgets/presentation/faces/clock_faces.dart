import 'package:material_ui/material_ui.dart';

import '../../domain/widget_content.dart';
import 'face_shared.dart';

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
      '${dayShort[now.weekday - 1].toUpperCase()} ${now.day} '
      '${monthLong[now.month - 1].substring(0, 3).toUpperCase()}'
      '$weekSuffix$amPm';

  if (size == '4x2') {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                dateLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      two(hour),
                      style: faceStyle(fg, 62, FontWeight.w800, const [
                        FontFeature.tabularFigures(),
                      ]),
                    ),
                    Text(
                      ':${two(now.minute)}',
                      style: faceStyle(muted, 62, FontWeight.w800, const [
                        FontFeature.tabularFigures(),
                      ]),
                    ),
                    if (showSec)
                      Text(
                        ' :${two(now.second)}',
                        style: faceStyle(accent, 24, FontWeight.w800, const [
                          FontFeature.tabularFigures(),
                        ]),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        dateLine,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
          fontSize: 12,
        ),
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            two(hour),
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 54,
              height: 0.95,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                two(now.minute),
                style: TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w800,
                  fontSize: 54,
                  height: 0.95,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (showSec)
                Text(
                  ' :${two(now.second)}',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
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
  DateTime now,
) {
  final first = DateTime(now.year, now.month);
  final lead = first.weekday - 1;
  final days = DateTime(now.year, now.month + 1, 0).day;
  final rows = ((lead + days) / 7).ceil();
  const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  final events = cMaps(c, 'events');
  final eventDays = <int>{};
  for (final e in events) {
    final d = e['day'];
    if (d is num && d.isFinite) eventDays.add(d.round());
  }
  final fallbackNote = cStr(c, 'event');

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
          if (size != '4x4' && fallbackNote.isNotEmpty)
            Flexible(
              child: Text(
                fallbackNote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(accent, 11, FontWeight.w800),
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

  if (size != '4x4') return grid;

  // 4x4 shows the month grid plus an upcoming agenda strip below.
  final upcoming =
      events
          .where(
            (e) => (e['day'] is num) && (e['day'] as num).round() >= now.day,
          )
          .toList()
        ..sort((a, b) => (a['day'] as num).compareTo(b['day'] as num));

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: grid),
      Divider(height: 12, color: fg.withValues(alpha: 0.12)),
      Text('Agenda', style: faceStyle(muted, 11, FontWeight.w800)),
      const SizedBox(height: 4),
      if (upcoming.isEmpty && fallbackNote.isEmpty)
        Text(
          'No upcoming events this month',
          style: faceStyle(muted, 12, FontWeight.w600),
        )
      else
        for (final e in upcoming.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${monthLong[now.month - 1].substring(0, 3)} ${(e['day'] as num).round()}',
                  style: faceStyle(accent, 12, FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${e['title'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 12),
                  ),
                ),
              ],
            ),
          ),
      if (upcoming.isEmpty && fallbackNote.isNotEmpty)
        Text(
          fallbackNote,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(fg, 12),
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
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(color: accent, shape: BoxShape.circle)
                : null,
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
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

Widget worldClockFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DateTime now,
) {
  final cities = cStrings(c, 'cities');
  final shown = cities.isEmpty ? ['Lagos'] : cities;
  final hour24 = cBool(c, 'hour24', true);
  final maxShown = size == '2x2' ? 2 : (size == '4x4' ? 6 : 3);

  String formatClock(DateTime t) {
    if (hour24) return '${two(t.hour)}:${two(t.minute)}';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final suffix = t.hour < 12 ? 'AM' : 'PM';
    return '$h:${two(t.minute)} $suffix';
  }

  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (size == '4x4') ...[
        Text(
          'WORLD CLOCK · STANDARD TIME',
          style: TextStyle(
            color: accent,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 6),
      ],
      for (final city in shown.take(maxShown))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Builder(
            builder: (context) {
              final t = cityTime(city, now.toUtc());
              final day = t.hour >= 6 && t.hour < 19;
              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: (day ? accent : muted).withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      day
                          ? Icons.wb_sunny_outlined
                          : Icons.nights_stay_outlined,
                      size: 14,
                      color: day ? accent : muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: faceStyle(fg, 14, FontWeight.w800),
                        ),
                        if (size != '2x2')
                          Text(
                            '${day ? 'Day' : 'Night'} · ${cityOffsetLabel(city)}',
                            style: faceStyle(muted, 10, FontWeight.w600),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    formatClock(t),
                    style: faceStyle(
                      fg,
                      size == '2x2' ? 14 : 16,
                      FontWeight.w800,
                      const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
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
  final progress = countdownProgress(start, target, now);
  final title = cStr(c, 'title', 'Countdown');
  final wide = size != '2x2';

  if (size == '4x4') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Ring(
              fraction: progress,
              color: accent,
              track: fg.withValues(alpha: 0.12),
              label: r.passed ? '🎉' : '${r.days}',
              fg: fg,
              size: 84,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 20, FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${target.day} ${monthLong[target.month - 1]} ${target.year}'
                    '${repeatYearly ? ' · Yearly' : ''}',
                    style: faceStyle(muted, 12, FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _countBox('${r.days}', 'DAYS', fg, accent, muted),
            const SizedBox(width: 8),
            _countBox('${r.hours}', 'HOURS', fg, accent, muted),
            const SizedBox(width: 8),
            _countBox('${r.minutes}', 'MINS', fg, accent, muted),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: fg.withValues(alpha: 0.12),
            color: accent,
          ),
        ),
      ],
    );
  }

  return Row(
    children: [
      Ring(
        fraction: progress,
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: r.passed ? '🎉' : '${r.days}',
        fg: fg,
      ),
      if (wide) ...[
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.passed
                    ? 'It\'s here!'
                    : '${r.days} days, ${r.hours}h ${r.minutes}m to go',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(fg, 17, FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(muted, 14),
              ),
              Text(
                '${target.day} ${monthLong[target.month - 1]} ${target.year}'
                '${repeatYearly ? ' · Yearly' : ''}',
                style: faceStyle(muted, 11, FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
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
        Text(label, style: faceStyle(accent, 10, FontWeight.w800)),
      ],
    ),
  ),
);
