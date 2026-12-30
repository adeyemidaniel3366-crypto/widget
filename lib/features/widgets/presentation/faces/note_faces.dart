import 'package:material_ui/material_ui.dart';

import '../../../../core/device/device_info.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

// Battery ring, countdown, quote, habit, note and tasks, as the Kotlin
// files of the same names draw them.

/// "45m", "2h" or "2h 5m".
String durationLabel(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

Widget batteryRingFace(Face f, DeviceInfo device) {
  final level = device.batteryLevel;
  final charging = device.isCharging ?? false;
  final minutes = device.chargeTimeRemainingMinutes ?? 0;
  final ring = Ring(
    f,
    (level ?? 0) / 100,
    96,
    stroke: 34 / 288,
    inset: 34 / 288,
    child: Line(level == null ? '—' : '$level%', f.fg, 22),
  );
  if (!f.wide) return Center(child: ring);
  return Fill(
    alignment: Alignment.center,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ring,
        const SizedBox(width: 16),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Line(
                switch (level) {
                  null => 'Battery unknown',
                  >= 100 when charging => 'Fully charged',
                  _ when charging => 'Charging',
                  <= 20 => 'Low battery',
                  _ => 'On battery',
                },
                f.fg,
                18,
              ),
              if (cBool(f.content, 'showRemaining', true) && minutes > 0) ...[
                const SizedBox(height: 4),
                Line(
                  '${durationLabel(minutes)} ${charging ? 'to full' : 'left'}',
                  f.muted,
                  14,
                  weight: FontWeight.w400,
                ),
              ],
              if (cBool(f.content, 'showCharging', true) && charging) ...[
                const SizedBox(height: 4),
                Line('Charging now', f.accent, 14),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

Widget countdownFace(Face f, DateTime now) {
  final c = f.content;
  final today = DateTime.utc(now.year, now.month, now.day);
  DateTime? date(String key) {
    final d = DateTime.tryParse(cStr(c, key));
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  final next = effectiveCountdownTarget(
    date('target') ?? today.add(const Duration(days: 36)),
    today,
    repeatYearly: cBool(c, 'repeatYearly'),
  );
  final target = DateTime.utc(next.year, next.month, next.day);
  final days = target.isAfter(today) ? target.difference(today).inDays : 0;
  final progress = countdownProgress(date('start'), target, today);
  final saved = cStr(c, 'title').trim();
  final title = saved.isEmpty ? 'Countdown' : saved;
  final number = days == 0 ? '🎉' : '$days';
  final bar = [
    if (progress != null) ...[const SizedBox(height: 10), FaceBar(f, progress)],
  ];
  if (!f.wide) {
    return FillColumn(
      children: [
        Line(number, f.accent, 36),
        Line(
          days == 0 ? "It's here!" : 'day${days == 1 ? '' : 's'} left',
          f.muted,
          12,
          weight: FontWeight.w500,
        ),
        const SizedBox(height: 6),
        Line(title, f.fg, 14, maxLines: 2),
        ...bar,
      ],
    );
  }
  return FillColumn(
    children: [
      Row(
        children: [
          Line(number, f.accent, 44),
          const SizedBox(width: 16),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Line(
                  days == 0
                      ? "It's here!"
                      : '$days day${days == 1 ? '' : 's'} to go',
                  f.fg,
                  18,
                ),
                Line(title, f.muted, 14, weight: FontWeight.w500),
                Line(todayKey(target), f.muted, 11, weight: FontWeight.w400),
              ],
            ),
          ),
        ],
      ),
      ...bar,
    ],
  );
}

/// [onNext] shows another of the built-in quotes, and is null when the
/// user typed their own.
Widget dailyQuoteFace(Face f, DateTime now, {required VoidCallback onNext}) {
  final (quote, author) = dailyQuoteFor(f.content, now);
  final style = cStr(f.content, 'style', 'serif');
  return Tappable(
    onTap: cStr(f.content, 'quote').trim().isEmpty ? onNext : null,
    child: FillColumn(
      children: [
        Line('“', f.accent.withValues(alpha: 0.7), 26),
        Line(
          quote,
          f.fg,
          f.tall ? 20 : 16,
          maxLines: f.tall ? 6 : 4,
          italic: style == 'serif',
          family: switch (style) {
            'sans' => null,
            'mono' => 'monospace',
            _ => 'serif',
          },
        ),
        const SizedBox(height: 6),
        Line(
          '— ${author.trim().isEmpty ? 'You' : author}',
          f.muted,
          12,
          weight: FontWeight.w500,
        ),
      ],
    ),
  );
}

Widget habitStreakFace(Face f, DateTime now, FaceUpdate update) {
  final checkins = cStrings(f.content, 'checkins');
  final stats = habitStats(checkins, now);
  final name = cStr(f.content, 'name').trim();
  final today = todayKey(now);
  return FillColumn(
    children: [
      Row(
        children: [
          Expanded(
            child: Line(
              stats.streak == 0 ? 'Start today' : '${stats.streak} day streak',
              f.fg,
              18,
              maxLines: 3,
            ),
          ),
          const SizedBox(width: 8),
          Tappable(
            onTap: () => update({
              'checkins': stats.checkedToday
                  ? [
                      for (final day in checkins)
                        if (day != today) day,
                    ]
                  : [...checkins, today],
            }),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 110),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(
                color: f.accent,
                shape: const StadiumBorder(),
              ),
              child: Line(
                stats.checkedToday ? 'Checked ✓' : 'Check in',
                f.onAccent,
                12,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Line(name.isEmpty ? 'Habit' : name, f.muted, 13, weight: FontWeight.w400),
    ],
  );
}

Widget pinnedNoteFace(Face f) {
  final (paper, heading, ink) = switch (cStr(f.content, 'paper')) {
    'white' => (0xFFFFFFFF, 0xFF6B655B, 0xFF1C1B19),
    'kraft' => (0xFFE0C49A, 0xFF5D4220, 0xFF2D1E0C),
    'slate' => (0xFF242830, 0xFF9EA7B8, 0xFFF1F3F7),
    _ => (0xFFF6E7C1, 0xFF8A6232, 0xFF3A2A16),
  };
  final (small, large) = switch (cStr(f.content, 'textSize')) {
    'small' => (13.0, 15.0),
    'large' => (20.0, 24.0),
    _ => (16.0, 18.0),
  };
  final title = cStr(f.content, 'title').trim();
  final body = cStr(f.content, 'body');
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Color(paper),
      borderRadius: BorderRadius.circular(16),
    ),
    child: FillColumn(
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: f.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Line(
                (title.isEmpty ? 'NOTE' : title).toUpperCase(),
                Color(heading),
                11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Line(
          body.trim().isEmpty ? 'Tap to add your note' : body,
          Color(ink),
          f.tall ? large : small,
          maxLines: f.tall ? 6 : 4,
        ),
      ],
    ),
  );
}

Widget tasksFace(Face f, FaceUpdate update) {
  final items = cMaps(f.content, 'items');
  final done = items.where((i) => i['done'] == true).length;
  final most = f.tall ? 7 : 3;
  Widget row(int i) {
    final checked = items[i]['done'] == true;
    return Semantics(
      checked: checked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => update({
          'items': [
            for (var j = 0; j < items.length; j++)
              j == i ? {...items[j], 'done': !checked} : items[j],
          ],
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: checked ? f.accent : f.muted,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: checked
                    ? FittedBox(child: Line('✓', f.onAccent, 11))
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Line(
                  '${items[i]['text'] ?? ''}',
                  checked ? f.muted : f.fg,
                  13,
                  struck: checked,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  return FillColumn(
    alignment: Alignment.topLeft,
    children: [
      Line('Tasks · $done/${items.length} done', f.muted, 11),
      const SizedBox(height: 6),
      for (var i = 0; i < items.length && i < most; i++) row(i),
      if (items.length > most)
        Line(
          '+${items.length - most} more',
          f.muted,
          11,
          weight: FontWeight.w400,
        ),
    ],
  );
}
