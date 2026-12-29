import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';

/// The face a widget will actually have on a home screen.
/// Sample numbers are labelled where the live source is not wired yet.
Widget buildWidgetFace({
  required WidgetDesign design,
  required WidgetConfig config,
  required Color fg,
  required Color accent,
  required bool onLight,
}) {
  final muted = fg.withValues(alpha: 0.68);
  final wide = config.size != '2x2';
  return switch (design.id) {
    'stacked_clock' => _StackedClock(fg: fg, accent: accent, muted: muted),
    'today_glance' => _TodayGlance(fg: fg, accent: accent, muted: muted),
    'month_calendar' => _MonthCalendar(fg: fg, accent: accent, muted: muted),
    'weather_now' => _WeatherNow(fg: fg, accent: accent, muted: muted, wide: wide),
    'battery_ring' => _BatteryFace(
      fg: fg,
      accent: accent,
      muted: muted,
      wide: wide,
      showRemaining: config.content['showRemaining'] as bool? ?? true,
      showCharging: config.content['showCharging'] as bool? ?? true,
    ),
    'tasks' => _Tasks(fg: fg, accent: accent, muted: muted),
    'pinned_note' => const _PinnedNote(),
    'daily_quote' => _Quote(fg: fg, muted: muted),
    'photo_frame' => const _PhotoFrame(),
    'countdown' => _Countdown(fg: fg, accent: accent, muted: muted, wide: wide),
    'quick_toggles' => _Toggles(fg: fg, accent: accent, onLight: onLight),
    'habit_streak' => _Habit(fg: fg, accent: accent, muted: muted),
    'world_clock' => _WorldClock(fg: fg, accent: accent, muted: muted),
    'pomodoro' => _Pomodoro(fg: fg, accent: accent, muted: muted, wide: wide),
    'now_playing' => _NowPlaying(fg: fg, accent: accent, muted: muted),
    'favourite_contacts' => _Contacts(fg: fg, muted: muted),
    'app_shortcuts' => _Shortcuts(fg: fg, muted: muted),
    'expense_snapshot' => _Expenses(fg: fg, accent: accent, muted: muted),
    'steps_activity' => _Steps(fg: fg, accent: accent, muted: muted, wide: wide),
    'sun_moon' => _SunMoon(fg: fg, accent: accent, muted: muted),
    'search_bar' => _SearchFace(fg: fg, accent: accent, onLight: onLight),
    'photo_slideshow' => const _Slideshow(),
    _ => _Fallback(design: design, fg: fg, accent: accent, muted: muted),
  };
}

class _StackedClock extends StatelessWidget {
  const _StackedClock({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          days[now.weekday - 1],
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.4,
            fontSize: 12,
          ),
        ),
        Text(
          now.hour.toString().padLeft(2, '0'),
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: 54,
            height: 0.9,
          ),
        ),
        Text(
          now.minute.toString().padLeft(2, '0'),
          style: TextStyle(
            color: muted,
            fontWeight: FontWeight.w800,
            fontSize: 54,
            height: 0.9,
          ),
        ),
      ],
    );
  }
}

class _TodayGlance extends StatelessWidget {
  const _TodayGlance({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              days[now.weekday - 1].toUpperCase(),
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
              ),
            ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Next', style: TextStyle(color: muted, fontSize: 12)),
              Text(
                'Design review',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              Text('16:30 · 25 min', style: TextStyle(color: muted, fontSize: 13)),
            ],
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wb_sunny_outlined, color: accent, size: 22),
            Text(
              '27°',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
            Text('Sample', style: TextStyle(color: muted, fontSize: 10)),
          ],
        ),
      ],
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1);
    final lead = first.weekday - 1;
    final days = DateTime(now.year, now.month + 1, 0).day;
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _monthName(now.month),
          style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Text(
                  l,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < 5; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: _cell(row * 7 + col - lead + 1, days, now.day)),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day, int days, int today) {
    if (day < 1 || day > days) return const SizedBox(height: 16);
    final isToday = day == today;
    final hasEvent = day == today + 1 || day == today + 4;
    return SizedBox(
      height: 16,
      child: Center(
        child: Container(
          width: 16,
          height: 16,
          alignment: Alignment.center,
          decoration: isToday
              ? BoxDecoration(color: accent, shape: BoxShape.circle)
              : null,
          child: Text(
            '$day',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: isToday
                  ? (accent.computeLuminance() > 0.5
                        ? const Color(0xFF1A1203)
                        : Colors.white)
                  : hasEvent
                  ? accent
                  : fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _WeatherNow extends StatelessWidget {
  const _WeatherNow({
    required this.fg,
    required this.accent,
    required this.muted,
    required this.wide,
  });
  final Color fg;
  final Color accent;
  final Color muted;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '27°',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 48,
                height: 0.9,
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Partly cloudy',
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Text('Lagos · sample', style: TextStyle(color: muted, fontSize: 12)),
                ],
              ),
            ),
            const Spacer(),
            Icon(Icons.wb_cloudy_outlined, color: accent, size: 28),
          ],
        ),
        if (wide) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              for (final pair in const [
                ('Now', '27'),
                ('1', '28'),
                ('2', '26'),
                ('3', '25'),
                ('4', '24'),
              ])
                Expanded(
                  child: Column(
                    children: [
                      Text(pair.$1, style: TextStyle(color: muted, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(
                        pair.$2,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _BatteryFace extends StatelessWidget {
  const _BatteryFace({
    required this.fg,
    required this.accent,
    required this.muted,
    required this.wide,
    required this.showRemaining,
    required this.showCharging,
  });
  final Color fg;
  final Color accent;
  final Color muted;
  final bool wide;
  final bool showRemaining;
  final bool showCharging;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Ring(fraction: 0.82, color: accent, track: fg.withValues(alpha: 0.12), label: '82%', fg: fg),
        if (wide) ...[
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showCharging)
                  Text(
                    'Charging',
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                if (showRemaining)
                  Text('42m to full', style: TextStyle(color: muted, fontSize: 14)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: 0.82,
                    minHeight: 8,
                    backgroundColor: fg.withValues(alpha: 0.12),
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tasks extends StatelessWidget {
  const _Tasks({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    const items = [
      (true, 'Reply to Ada'),
      (true, 'Pick up parcel'),
      (false, 'Sketch the clock face'),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: item.$1 ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: item.$1 ? accent : muted, width: 1.6),
                  ),
                  child: item.$1
                      ? Icon(
                          Icons.check,
                          size: 14,
                          color: accent.computeLuminance() > 0.5
                              ? const Color(0xFF1A1203)
                              : Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Text(
                  item.$1 ? item.$2 : item.$2,
                  style: TextStyle(
                    color: item.$1 ? muted : fg,
                    fontWeight: FontWeight.w700,
                    decoration: item.$1 ? TextDecoration.lineThrough : null,
                    decorationColor: muted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PinnedNote extends StatelessWidget {
  const _PinnedNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF6E7C1),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'NOTE',
            style: TextStyle(
              color: Color(0xFF8A6232),
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              fontSize: 11,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Buy plant milk\nand a new notebook.',
            style: TextStyle(
              color: Color(0xFF3A2A16),
              fontWeight: FontWeight.w700,
              fontSize: 18,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote({required this.fg, required this.muted});
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '“',
          style: TextStyle(
            color: fg.withValues(alpha: 0.25),
            fontSize: 36,
            height: 0.6,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          'Small steps,\nevery day.',
          style: TextStyle(
            color: fg,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1.15,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 6),
        Text('Daily quote', style: TextStyle(color: muted, fontSize: 12)),
      ],
    );
  }
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF2C14E), Color(0xFFE4572E), Color(0xFF1E3A4C)],
              ),
            ),
          ),
          Positioned(
            right: -10,
            top: 8,
            child: Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: Color(0xFFFFE7B0),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const Positioned(
            left: 12,
            bottom: 10,
            child: Text(
              'Lagos dusk',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                shadows: [Shadow(color: Color(0x88000000), blurRadius: 8)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({
    required this.fg,
    required this.accent,
    required this.muted,
    required this.wide,
  });
  final Color fg;
  final Color accent;
  final Color muted;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Ring(fraction: 0.64, color: accent, track: fg.withValues(alpha: 0.12), label: '36', fg: fg),
        if (wide) ...[
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'days to go',
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 18),
                ),
                Text('Trip to Accra', style: TextStyle(color: muted)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < 10; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: i < 6 ? accent : fg.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Toggles extends StatelessWidget {
  const _Toggles({required this.fg, required this.accent, required this.onLight});
  final Color fg;
  final Color accent;
  final bool onLight;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.flashlight_on, 'Torch', true),
      (Icons.wifi, 'Wifi', true),
      (Icons.screen_rotation, 'Rotate', false),
      (Icons.do_not_disturb_on, 'Focus', false),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final item in items)
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: item.$3
                        ? [
                            Color.lerp(accent, Colors.white, 0.25)!,
                            accent,
                          ]
                        : [
                            onLight ? const Color(0xFFFFFFFF) : const Color(0xFF2A2C32),
                            onLight ? const Color(0xFFE7E0D4) : const Color(0xFF17181C),
                          ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (item.$3 ? accent : Colors.black).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: Icon(
                  item.$1,
                  color: item.$3
                      ? (accent.computeLuminance() > 0.5
                            ? const Color(0xFF1A1203)
                            : Colors.white)
                      : fg,
                ),
              ),
              const SizedBox(height: 6),
              Text(item.$2, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
      ],
    );
  }
}

class _Habit extends StatelessWidget {
  const _Habit({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.local_fire_department, color: accent),
            const SizedBox(width: 8),
            Text(
              '12 day streak',
              style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: i < 5 ? accent : fg.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: i < 5
                          ? Icon(
                              Icons.check,
                              size: 14,
                              color: accent.computeLuminance() > 0.5
                                  ? const Color(0xFF1A1203)
                                  : Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(days[i], style: TextStyle(color: muted, fontSize: 11)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _WorldClock extends StatelessWidget {
  const _WorldClock({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    String hhmm(int offset) {
      final t = now.add(Duration(hours: offset));
      return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }

    final rows = [
      ('Lagos', hhmm(1), true),
      ('London', hhmm(0), true),
      ('Tokyo', hhmm(9), false),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Icon(
                  row.$3 ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                  size: 16,
                  color: row.$3 ? accent : muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    row.$1,
                    style: TextStyle(color: fg, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  row.$2,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Pomodoro extends StatelessWidget {
  const _Pomodoro({
    required this.fg,
    required this.accent,
    required this.muted,
    required this.wide,
  });
  final Color fg;
  final Color accent;
  final Color muted;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Ring(fraction: 0.42, color: accent, track: fg.withValues(alpha: 0.12), label: '15:00', fg: fg, labelSize: 16),
        if (wide) ...[
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Focus', style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 20)),
                Text('Session 2 of 4', style: TextStyle(color: muted)),
                const SizedBox(height: 8),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: accent.computeLuminance() > 0.5
                        ? const Color(0xFF1A1203)
                        : Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E3A4C), Color(0xFFE4572E), Color(0xFFF0A202)],
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x44000000), blurRadius: 8, offset: Offset(0, 4)),
            ],
          ),
          child: const Icon(Icons.music_note, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Golden Hour',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 16),
              ),
              Text('Kofi & The Tide', style: TextStyle(color: muted, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.skip_previous_rounded, color: fg, size: 26),
                  const SizedBox(width: 6),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    child: Icon(
                      Icons.pause_rounded,
                      size: 18,
                      color: accent.computeLuminance() > 0.5
                          ? const Color(0xFF1A1203)
                          : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.skip_next_rounded, color: fg, size: 26),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Contacts extends StatelessWidget {
  const _Contacts({required this.fg, required this.muted});
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    const people = [
      ('AD', 'Ada', Color(0xFFE4572E)),
      ('KO', 'Kofi', Color(0xFF0E8A86)),
      ('AM', 'Amara', Color(0xFF1A73E8)),
      ('CH', 'Chi', Color(0xFFC2410C)),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final p in people)
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color.lerp(p.$3, Colors.white, 0.3)!, p.$3],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.$3.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  p.$1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(p.$2, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
      ],
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.fg, required this.muted});
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    const apps = [
      (Icons.phone, 'Phone', Color(0xFF2F7D32)),
      (Icons.map, 'Maps', Color(0xFF1A73E8)),
      (Icons.photo_camera, 'Camera', Color(0xFF3A342C)),
      (Icons.edit_note, 'Notes', Color(0xFFC2410C)),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final app in apps)
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: app.$3,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(app.$1, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 6),
              Text(app.$2, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
      ],
    );
  }
}

class _Expenses extends StatelessWidget {
  const _Expenses({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    const bars = [0.35, 0.55, 0.4, 0.8, 0.62, 0.48, 0.9];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Today', style: TextStyle(color: muted, fontSize: 12)),
        Text(
          '₦12,400',
          style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 28, height: 1.05),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final b in bars)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: b > 0.75 ? accent : fg.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: SizedBox(height: 36 * b),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({
    required this.fg,
    required this.accent,
    required this.muted,
    required this.wide,
  });
  final Color fg;
  final Color accent;
  final Color muted;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Ring(
          fraction: 0.9,
          color: accent,
          track: fg.withValues(alpha: 0.12),
          label: '7.2k',
          fg: fg,
          labelSize: 16,
        ),
        if (wide) ...[
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '7,248 steps',
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 18),
                ),
                Text('752 to the 8,000 goal', style: TextStyle(color: muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SunMoon extends StatelessWidget {
  const _SunMoon({required this.fg, required this.accent, required this.muted});
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          height: 54,
          width: double.infinity,
          child: CustomPaint(
            painter: _ArcPainter(accent, fg.withValues(alpha: 0.2)),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Rise 06:24', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
            Text('Set 18:41', style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.accent, this.track);
  final Color accent;
  final Color track;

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
    canvas.drawArc(rect, math.pi, math.pi * 0.62, false, paint);
    final angle = math.pi + math.pi * 0.62;
    final center = rect.center;
    final radius = rect.width / 2;
    final dot = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawCircle(dot, 6, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) => oldDelegate.accent != accent;
}

class _SearchFace extends StatelessWidget {
  const _SearchFace({required this.fg, required this.accent, required this.onLight});
  final Color fg;
  final Color accent;
  final bool onLight;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: onLight ? const Color(0xFFF4EFE6) : const Color(0xFF0E0F12),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: fg.withValues(alpha: 0.12)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.search, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Search apps, widgets, web',
                  style: TextStyle(color: fg.withValues(alpha: 0.55), fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.mic_none, color: fg.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Slideshow extends StatelessWidget {
  const _Slideshow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: const SizedBox(
              height: 92,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1E3A4C), Color(0xFF0E8A86)],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Harbour',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: const SizedBox(
              height: 92,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFF2C14E), Color(0xFFE4572E)],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Dusk',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.design,
    required this.fg,
    required this.accent,
    required this.muted,
  });
  final WidgetDesign design;
  final Color fg;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(design.icon, color: accent, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(design.name, style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
              Text(design.tagline, style: TextStyle(color: muted)),
            ],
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
    required this.track,
    required this.label,
    required this.fg,
    this.labelSize = 18,
  });
  final double fraction;
  final Color color;
  final Color track;
  final String label;
  final Color fg;
  final double labelSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      height: 86,
      child: CustomPaint(
        painter: _RingPainter(fraction, color, track),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: labelSize,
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
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    canvas.drawArc(rect.deflate(6), 0, math.pi * 2, false, stroke..color = track);
    canvas.drawArc(
      rect.deflate(6),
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

String _monthName(int month) {
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return names[month - 1];
}
