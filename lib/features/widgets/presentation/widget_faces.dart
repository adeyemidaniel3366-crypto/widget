import 'dart:async';
import 'dart:convert';

<<<<<<< HEAD
=======
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
import 'package:material_ui/material_ui.dart';

import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import '../domain/widget_content.dart';
import 'faces/clock_faces.dart';
import 'faces/face_shared.dart';
import 'faces/glance_faces.dart';
import 'faces/media_faces.dart';
import 'faces/productivity_faces.dart';
import 'faces/system_faces.dart';
import 'faces/wellbeing_faces.dart';

export 'faces/face_shared.dart' show ContentChanged, PhotoShape;
export 'faces/system_faces.dart' show kShortcutIconMap;

/// The face a widget has on a home screen — live and interactive.
/// Content comes from the editor inputs in [WidgetConfig.content].
Widget buildWidgetFace({
  required WidgetDesign design,
  required WidgetConfig config,
  required Color fg,
  required Color accent,
  required bool onLight,
  ContentChanged? onContentChanged,
}) => _FaceHost(
  design: design,
  config: config,
  fg: fg,
  accent: accent,
  onLight: onLight,
  onContentChanged: onContentChanged,
);

const _ticking = {
  'stacked_clock',
  'today_glance',
  'month_calendar',
  'countdown',
  'quick_toggles',
  'world_clock',
  'pomodoro',
  'now_playing',
  'photo_slideshow',
  'sun_moon',
};

class _FaceHost extends ConsumerStatefulWidget {
  const _FaceHost({
    required this.design,
    required this.config,
    required this.fg,
    required this.accent,
    required this.onLight,
    this.onContentChanged,
  });
  final WidgetDesign design;
  final WidgetConfig config;
  final Color fg;
  final Color accent;
  final bool onLight;
  final ContentChanged? onContentChanged;

  @override
  ConsumerState<_FaceHost> createState() => _FaceHostState();
}

class _FaceHostState extends ConsumerState<_FaceHost>
    with WidgetsBindingObserver {
  /// Faces that display real device information.
  bool get _usesDeviceInfo =>
      widget.design.id == 'quick_toggles' || widget.design.id == 'battery_ring';

  Timer? _deviceTimer;
  late ContentMap _content;
  Timer? _timer;

  Duration? get _tickInterval {
    if (!_ticking.contains(widget.design.id)) return null;
    return switch (widget.design.id) {
      'stacked_clock' =>
        cBool(_content, 'showSeconds', true)
            ? const Duration(seconds: 1)
            : const Duration(seconds: 20),
      'pomodoro' || 'now_playing' => const Duration(seconds: 1),
      'photo_slideshow' => Duration(
        seconds: cNum(_content, 'interval', 4).round().clamp(2, 30),
      ),
      'countdown' => const Duration(seconds: 20),
      _ => const Duration(seconds: 30),
    };
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    final interval = _tickInterval;
    if (interval != null) {
      _timer = Timer.periodic(interval, (_) => _tick());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _content = contentFor(widget.design.id, widget.config.content);
    _restartTimer();
    _restartDeviceTimer();
  }

  /// Battery/storage change slowly; re-read every 30s while a
  /// device-info face is visible, and immediately on app resume.
  void _restartDeviceTimer() {
    _deviceTimer?.cancel();
    _deviceTimer = null;
    if (_usesDeviceInfo) {
      _deviceTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => ref.invalidate(deviceInfoProvider),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _usesDeviceInfo) {
      ref.invalidate(deviceInfoProvider);
    }
  }

  @override
  void didUpdateWidget(_FaceHost old) {
    super.didUpdateWidget(old);
    if (old.design.id != widget.design.id) {
      _content = contentFor(widget.design.id, widget.config.content);
      _restartTimer();
      _restartDeviceTimer();
      return;
    }
    final incoming = contentFor(widget.design.id, widget.config.content);
    if (jsonEncode(incoming) != jsonEncode(_content) &&
        jsonEncode(widget.config.content) != jsonEncode(old.config.content)) {
      final oldInterval = _tickInterval;
      _content = incoming;
      if (_tickInterval != oldInterval) {
        _restartTimer();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _deviceTimer?.cancel();
    super.dispose();
  }

  void _update(ContentMap patch) {
    final oldInterval = _tickInterval;
    setState(() => _content = {..._content, ...patch});
    if (_tickInterval != oldInterval) _restartTimer();
    widget.onContentChanged?.call(_content);
  }

  void _tick() {
    if (!mounted) return;
    final id = widget.design.id;
    if (id == 'pomodoro' && cBool(_content, 'running')) {
      final endsAt = cNum(_content, 'endsAt').toInt();
      if (endsAt > 0 && DateTime.now().millisecondsSinceEpoch >= endsAt) {
        final sessions = cNum(_content, 'sessions', 0).round();
        _update({
          'running': false,
          'remaining': 0,
          'endsAt': 0,
          'sessions': sessions + 1,
        });
        return;
      }
    }
    if (id == 'now_playing' && cBool(_content, 'playing')) {
      final total = nowPlayingDuration(_content);
      if (nowPlayingProgress(_content) >= total) {
        final tracks = cStrings(_content, 'tracks');
        if (tracks.isNotEmpty) {
          _update({
            'index': (cNum(_content, 'index').toInt() + 1) % tracks.length,
            'progress': 0,
            'startedAt': DateTime.now().millisecondsSinceEpoch,
          });
          return;
        }
      }
    }
    if (id == 'photo_slideshow') {
      if (MediaQuery.disableAnimationsOf(context)) return;
      final urls = cStrings(_content, 'urls');
      if (urls.length > 1) {
        setState(
          () => _content = {
            ..._content,
            'index': (cNum(_content, 'index').toInt() + 1) % urls.length,
          },
        );
      }
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.fg;
    final accent = widget.accent;
    final muted = fg.withValues(alpha: 0.68);
<<<<<<< HEAD
    final size = widget.config.size;
    final c = _content;
    final now = DateTime.now();
    return switch (widget.design.id) {
      'stacked_clock' => stackedClockFace(c, fg, accent, muted, size, now),
      'today_glance' => todayGlanceFace(c, fg, accent, muted, size, now),
      'month_calendar' => monthCalendarFace(c, fg, accent, muted, size, now),
      'weather_now' => weatherNowFace(c, fg, accent, muted, size),
      'battery_ring' => batteryRingFace(c, fg, accent, muted, size),
      'tasks' => tasksFace(c, fg, accent, muted, size, _update),
      'pinned_note' => pinnedNoteFace(c, size),
      'daily_quote' => dailyQuoteFace(c, fg, accent, muted, size, _update, now),
      'photo_frame' => photoFrameFace(c),
      'countdown' => countdownFace(c, fg, accent, muted, size, now),
      'quick_toggles' => quickTogglesFace(
=======
    final wide = widget.config.size != '2x2';
    final device = _usesDeviceInfo
        ? ref.watch(deviceInfoProvider).value ?? DeviceInfo.unavailable
        : DeviceInfo.unavailable;
    final c = _content;
    final now = DateTime.now();
    return switch (widget.design.id) {
      'stacked_clock' => _stackedClock(c, fg, accent, muted, now),
      'today_glance' => _todayGlance(c, fg, accent, muted, now),
      'month_calendar' => _monthCalendar(c, fg, accent, muted, now),
      'weather_now' => _weatherNow(c, fg, accent, muted, wide),
      'battery_ring' => _batteryFace(c, fg, accent, muted, wide, device),
      'tasks' => _tasks(c, fg, accent, muted, _update),
      'pinned_note' => _pinnedNote(c),
      'daily_quote' => _quote(c, fg, accent, muted, _update),
      'photo_frame' => _photoFrame(c),
      'countdown' => _countdown(c, fg, accent, muted, wide, now),
      'quick_toggles' => _quickToggles(
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
        c,
        fg,
        accent,
        muted,
        widget.onLight,
        size,
        _update,
        now,
        device,
      ),
      'habit_streak' => habitStreakFace(
        c,
        fg,
        accent,
        muted,
        size,
        _update,
        now,
      ),
      'world_clock' => worldClockFace(c, fg, accent, muted, size, now),
      'pomodoro' => pomodoroFace(c, fg, accent, muted, size, _update),
      'now_playing' => nowPlayingFace(c, fg, accent, muted, size, _update),
      'favourite_contacts' => favouriteContactsFace(
        context,
        c,
        fg,
        accent,
        muted,
        size,
      ),
      'app_shortcuts' => appShortcutsFace(context, c, fg, accent, muted, size),
      'expense_snapshot' => expenseSnapshotFace(
        context,
        c,
        fg,
        accent,
        muted,
        size,
        _update,
      ),
      'steps_activity' => stepsActivityFace(
        c,
        fg,
        accent,
        muted,
        size,
        _update,
      ),
      'sun_moon' => sunMoonFace(c, fg, accent, muted, size, now),
      'search_bar' => SearchFace(
        hint: cStr(c, 'hint', 'Search widgets…'),
        fg: fg,
        accent: accent,
        onLight: widget.onLight,
        size: size,
      ),
      'photo_slideshow' => photoSlideshowFace(c, fg, accent, _update),
      _ => _fallback(widget.design, fg, accent, muted),
    };
  }
}

<<<<<<< HEAD
Widget _fallback(WidgetDesign design, Color fg, Color accent, Color muted) =>
    Row(
      children: [
        Icon(design.icon, color: accent, size: 32),
        const SizedBox(width: 12),
=======
const _trackSeconds = 210;

int _nowPlayingProgress(ContentMap c) {
  var progress = cNum(c, 'progress').toInt();
  if (cBool(c, 'playing')) {
    final startedAt = cNum(c, 'startedAt').toInt();
    if (startedAt > 0) {
      progress += (DateTime.now().millisecondsSinceEpoch - startedAt) ~/ 1000;
    }
  }
  return progress.clamp(0, _trackSeconds);
}

TextStyle _style(Color color, double size, [FontWeight w = FontWeight.w700]) =>
    TextStyle(color: color, fontSize: size, fontWeight: w, height: 1.1);

Color _onColor(Color bg) =>
    bg.computeLuminance() > 0.45 ? const Color(0xFF1A1203) : Colors.white;

const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _dayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthLong = [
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

Widget _stackedClock(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  DateTime now,
) {
  final hour24 = cBool(c, 'hour24', true);
  final hour = hour24 ? now.hour : (now.hour % 12 == 0 ? 12 : now.hour % 12);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        '${_dayShort[now.weekday - 1].toUpperCase()} ${now.day} '
        '${_monthLong[now.month - 1].substring(0, 3).toUpperCase()}'
        '${hour24 ? '' : (now.hour < 12 ? ' · AM' : ' · PM')}',
        style: TextStyle(
          color: accent,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
          fontSize: 12,
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          two(hour),
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: 54,
            height: 0.95,
          ),
        ),
      ),
      Row(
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
            ),
          ),
          if (cBool(c, 'showSeconds', true))
            Text(
              ' :${two(now.second)}',
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
        ],
      ),
    ],
  );
}

Widget _todayGlance(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  DateTime now,
) {
  return Row(
    children: [
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _dayShort[now.weekday - 1].toUpperCase(),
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
          Text(_monthLong[now.month - 1], style: _style(muted, 12)),
        ],
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Next', style: _style(muted, 12)),
            Text(
              cStr(c, 'event', 'Nothing planned'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _style(fg, 16, FontWeight.w800),
            ),
            if (cStr(c, 'eventTime').isNotEmpty)
              Text(cStr(c, 'eventTime'), style: _style(muted, 13)),
          ],
        ),
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wb_sunny_outlined, color: accent, size: 22),
          Text(
            '${cStr(c, 'temp', '—')}°',
            style: _style(fg, 22, FontWeight.w800),
          ),
          Text('You set this', style: _style(muted, 10)),
        ],
      ),
    ],
  );
}

Widget _monthCalendar(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  DateTime now,
) {
  final first = DateTime(now.year, now.month);
  final lead = first.weekday - 1;
  final days = DateTime(now.year, now.month + 1, 0).day;
  final rows = ((lead + days) / 7).ceil();
  const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '${_monthLong[now.month - 1]} ${now.year}',
              style: _style(fg, 16, FontWeight.w800),
            ),
          ),
          if (cStr(c, 'event').isNotEmpty)
            Flexible(
              child: Text(
                cStr(c, 'event'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(accent, 12, FontWeight.w800),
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
                style: _style(muted, 10, FontWeight.w800),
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
}

Widget _calendarCell(int day, int days, int today, Color fg, Color accent) {
  if (day < 1 || day > days) return const SizedBox.shrink();
  final isToday = day == today;
  return Center(
    child: Container(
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
          color: isToday ? _onColor(accent) : fg,
        ),
      ),
    ),
  );
}

Widget _weatherNow(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool wide,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${cStr(c, 'temp', '—')}°',
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 48,
              height: 0.9,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cStr(c, 'condition'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(fg, 14, FontWeight.w800),
                  ),
                  Text(
                    '${cStr(c, 'city')} · entered by you',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(muted, 12),
                  ),
                ],
              ),
            ),
          ),
          Icon(Icons.wb_cloudy_outlined, color: accent, size: 28),
        ],
      ),
      if (wide) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            _weatherStat('High', '${cStr(c, 'high', '—')}°', fg, muted),
            _weatherStat('Low', '${cStr(c, 'low', '—')}°', fg, muted),
            _weatherStat('Now', '${cStr(c, 'temp', '—')}°', fg, muted),
          ],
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
          Text(label, style: _style(muted, 11)),
          Text(value, style: _style(fg, 16, FontWeight.w800)),
        ],
      ),
    );

Widget _batteryFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool wide,
  DeviceInfo device,
) {
  // Real battery from the device; null on platforms that cannot
  // report it (shown as unavailable, never invented).
  final level = device.batteryLevel;
  final charging = device.isCharging ?? false;
  final minutes = device.chargeTimeRemainingMinutes ?? 0;
  return Row(
    children: [
      _Ring(
        fraction: (level ?? 0) / 100,
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: device.batteryLabel,
        fg: fg,
      ),
      if (wide) ...[
        const SizedBox(width: 16),
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
<<<<<<< HEAD
              Text(design.name, style: faceStyle(fg, 16, FontWeight.w800)),
              Text(design.tagline, style: faceStyle(muted, 13)),
=======
              if (cBool(c, 'showCharging', true))
                Text(
                  level == null
                      ? 'Battery unavailable'
                      : level >= 100
                      ? 'Fully charged'
                      : charging
                      ? 'Charging'
                      : level <= 20
                      ? 'Low battery'
                      : 'On battery',
                  style: _style(fg, 22, FontWeight.w800),
                ),
              if (cBool(c, 'showRemaining', true) && minutes > 0)
                Text(
                  charging ? '${minutes}m to full' : '${minutes}m left',
                  style: _style(muted, 14),
                ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (level ?? 0) / 100,
                  minHeight: 8,
                  backgroundColor: fg.withValues(alpha: 0.12),
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                device.hasBattery
                    ? 'Live from your device.'
                    : 'Battery level shows in the Android app.',
                style: _style(muted, 10),
              ),
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
            ],
          ),
        ),
      ],
    );
<<<<<<< HEAD
=======
  }
  final doneCount = items.where((i) => i['done'] == true).length;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Tasks · $doneCount/${items.length} done',
        style: _style(muted, 12, FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            final done = item['done'] == true;
            return Semantics(
              checked: done,
              label: '${item['text'] ?? 'Task'}',
              child: InkWell(
                onTap: () {
                  final next = [
                    for (var j = 0; j < items.length; j++)
                      j == i ? {...items[j], 'done': !done} : items[j],
                  ];
                  update({'items': next});
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: done ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: done ? accent : muted,
                              width: 1.6,
                            ),
                          ),
                          child: done
                              ? Icon(
                                  Icons.check,
                                  size: 15,
                                  color: _onColor(accent),
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${item['text'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: done ? muted : fg,
                              fontWeight: FontWeight.w700,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

Widget _pinnedNote(ContentMap c) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
    decoration: BoxDecoration(
      color: const Color(0xFFF6E7C1),
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 8,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          cStr(c, 'title', 'NOTE').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF8A6232),
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 4),
        Flexible(
          child: Text(
            cStr(c, 'body'),
            overflow: TextOverflow.ellipsis,
            maxLines: 5,
            style: const TextStyle(
              color: Color(0xFF3A2A16),
              fontWeight: FontWeight.w700,
              fontSize: 18,
              height: 1.2,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _quote(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  _Update update,
) {
  final custom = cStr(c, 'quote').trim();
  final index = cNum(c, 'index').toInt() % kBundledQuotes.length;
  final (quote, author) = custom.isNotEmpty
      ? (custom, cStr(c, 'author', 'You'))
      : kBundledQuotes[index < 0 ? 0 : index];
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
                color: accent.withValues(alpha: 0.6),
                fontSize: 32,
                height: 0.6,
                fontWeight: FontWeight.w800,
              ),
            ),
            Flexible(
              child: Text(
                quote,
                overflow: TextOverflow.ellipsis,
                maxLines: 4,
                style: TextStyle(
                  color: fg,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text('— $author', style: _style(muted, 12)),
          ],
        ),
      ),
      if (custom.isEmpty)
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            icon: Icon(Icons.refresh, color: accent, size: 20),
            tooltip: 'Next quote',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                update({'index': (index + 1) % kBundledQuotes.length}),
          ),
        ),
    ],
  );
}

Widget _photoBox(String url, String caption, List<Color> gradient) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (url.trim().isNotEmpty)
          CachedNetworkImage(
            imageUrl: url.trim(),
            fit: BoxFit.cover,
            memCacheWidth: 800,
            placeholder: (_, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
              ),
            ),
            errorWidget: (_, _, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
              ),
              child: const Center(
                child: Icon(Icons.broken_image_outlined, color: Colors.white70),
              ),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient,
              ),
            ),
          ),
        if (caption.isNotEmpty)
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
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

Widget _photoFrame(ContentMap c) => _photoBox(
  cStr(c, 'url'),
  cStr(c, 'caption'),
  const [Color(0xFFF2C14E), Color(0xFFE4572E), Color(0xFF1E3A4C)],
);

Widget _countdown(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool wide,
  DateTime now,
) {
  final target =
      DateTime.tryParse(cStr(c, 'target')) ?? now.add(const Duration(days: 36));
  final r = countdownRemaining(target, now);
  return Row(
    children: [
      _Ring(
        fraction: r.passed ? 1 : (1 - (r.days / 60)).clamp(0.05, 1),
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
                style: _style(fg, 18, FontWeight.w800),
              ),
              Text(
                cStr(c, 'title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(muted, 14),
              ),
              Text(
                '${target.day} ${_monthLong[target.month - 1]} ${target.year}',
                style: _style(muted, 12),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Device-dashboard face modelled on the user's screenshot:
/// dark rounded tiles, toggle squares, date, DevInfo chip tile,
/// storage bar, battery ring, Android version and device model.
Widget _quickToggles(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool onLight,
  _Update update,
  DateTime now,
  DeviceInfo device,
) {
  final tile = onLight
      ? Colors.white.withValues(alpha: 0.55)
      : Colors.black.withValues(alpha: 0.45);
  // Storage, battery, chip, model and Android version are read
  // from the device; unavailable fields render as "—".
  final battery = device.batteryLevel;

  Widget box(Widget child, {Color? color, Gradient? gradient}) => Container(
    margin: const EdgeInsets.all(3),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: gradient == null ? (color ?? tile) : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  Widget toggle(String key, IconData icon, String label) {
    final on = cBool(c, key);
    return Expanded(
      child: Semantics(
        toggled: on,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => update({key: !on}),
          child: box(
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: on ? accent : muted),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  style: _style(on ? fg : muted, 10, FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  return Column(
    children: [
      Expanded(
        flex: 3,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggle('wifi', Icons.wifi, 'Wi-Fi'),
            toggle('data', Icons.signal_cellular_alt, 'Data'),
            Expanded(
              flex: 2,
              child: box(
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_dayLong[now.weekday - 1]}, ${_monthLong[now.month - 1]} ${now.day}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _style(fg, 15),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Storage Free', style: _style(fg, 12)),
                    Text(
                      device.storageFreeLabel,
                      style: _style(fg, 20, FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: device.storageFreeFraction,
                        minHeight: 10,
                        backgroundColor: fg.withValues(alpha: 0.18),
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      Expanded(
        flex: 3,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggle('bluetooth', Icons.bluetooth, 'Bluetooth'),
            toggle('location', Icons.location_on_outlined, 'Location'),
            Expanded(
              flex: 2,
              child: box(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('DevInfo', style: _style(fg, 15)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.memory, size: 16, color: accent),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            device.chipLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _style(fg, 17, FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(accent, Colors.black, 0.45)!,
                    Color.lerp(accent, Colors.black, 0.8)!,
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.smartphone, color: muted, size: 24),
                    const SizedBox(height: 4),
                    Text(
                      device.deviceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(fg, 14, FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      Expanded(
        flex: 2,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 2,
              child: box(
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Ring(
                      fraction: (battery ?? 0) / 100,
                      color: accent,
                      track: fg.withValues(alpha: 0.15),
                      label: '',
                      fg: fg,
                      size: 44,
                      icon: Icons.battery_std,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      device.batteryLabel,
                      style: _style(fg, 20, FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Center(
                  child: Text(
                    device.source == DeviceInfoSource.web
                        ? 'Web preview'
                        : device.androidLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(fg, 15),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Center(
                  child: Text(
                    '${_dayShort[now.weekday - 1]} ${two(now.hour)}:${two(now.minute)}',
                    style: _style(muted, 13, FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _habit(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  _Update update,
  DateTime now,
) {
  final checkins = cStrings(c, 'checkins');
  final stats = habitStats(checkins, now);
  final goal = cNum(c, 'goal', 5).round();
  final weekCount = stats.week.where((d) => d).length;
  const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(Icons.local_fire_department, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${stats.streak} day streak',
              style: _style(fg, 18, FontWeight.w800),
            ),
          ),
          FilledButton.tonal(
            onPressed: () {
              final key = todayKey(now);
              final next = stats.checkedToday
                  ? checkins.where((d) => d != key).toList()
                  : [...checkins, key];
              update({'checkins': next});
            },
            child: Text(stats.checkedToday ? 'Checked ✓' : 'Check in'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        '${cStr(c, 'name')} · $weekCount/$goal this week',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _style(muted, 13),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: stats.week[i] ? accent : fg.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: i == now.weekday - 1
                          ? Border.all(color: accent, width: 2)
                          : null,
                    ),
                    child: stats.week[i]
                        ? Icon(Icons.check, size: 15, color: _onColor(accent))
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(days[i], style: _style(muted, 11)),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

Widget _worldClock(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  DateTime now,
) {
  final cities = cStrings(c, 'cities');
  final shown = cities.isEmpty ? ['Lagos'] : cities;
  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final city in shown.take(4))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Builder(
                builder: (context) {
                  final t = cityTime(city, now.toUtc());
                  final day = t.hour >= 6 && t.hour < 19;
                  return Icon(
                    day ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                    size: 16,
                    color: day ? accent : muted,
                  );
                },
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(city, style: _style(fg, 14))),
              Text(
                () {
                  final t = cityTime(city, now.toUtc());
                  return '${two(t.hour)}:${two(t.minute)}';
                }(),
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

Widget _pomodoro(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool wide,
  _Update update,
) {
  final minutes = cNum(c, 'minutes', 25).round().clamp(1, 180);
  final running = cBool(c, 'running');
  var remaining = cNum(c, 'remaining', minutes * 60).round();
  if (running) {
    final endsAt = cNum(c, 'endsAt').toInt();
    if (endsAt > 0) {
      remaining = ((endsAt - DateTime.now().millisecondsSinceEpoch) / 1000)
          .ceil()
          .clamp(0, minutes * 60);
    }
  }
  final label = '${two(remaining ~/ 60)}:${two(remaining % 60)}';
  return Row(
    children: [
      _Ring(
        fraction: minutes == 0 ? 0 : remaining / (minutes * 60),
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: label,
        fg: fg,
        labelSize: 16,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              remaining == 0 ? 'Done — take a break' : 'Focus $minutes min',
              style: _style(fg, 18, FontWeight.w800),
            ),
            Text(running ? 'Running…' : 'Paused', style: _style(muted, 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filled(
                  icon: Icon(
                    running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  tooltip: running ? 'Pause' : 'Start',
                  onPressed: () {
                    if (running) {
                      update({
                        'running': false,
                        'remaining': remaining,
                        'endsAt': 0,
                      });
                    } else {
                      final startFrom = remaining == 0
                          ? minutes * 60
                          : remaining;
                      update({
                        'running': true,
                        'remaining': startFrom,
                        'endsAt':
                            DateTime.now().millisecondsSinceEpoch +
                            startFrom * 1000,
                      });
                    }
                  },
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  icon: const Icon(Icons.restart_alt),
                  tooltip: 'Reset',
                  onPressed: () => update({
                    'running': false,
                    'remaining': minutes * 60,
                    'endsAt': 0,
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _nowPlaying(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  _Update update,
) {
  final tracks = cStrings(c, 'tracks');
  final list = tracks.isEmpty ? ['No track|Edit in the editor'] : tracks;
  final index = cNum(c, 'index').toInt() % list.length;
  final parts = list[index < 0 ? 0 : index].split('|');
  final title = parts.first.trim();
  final artist = parts.length > 1 ? parts[1].trim() : '';
  final playing = cBool(c, 'playing');
  final progress = _nowPlayingProgress(c);

  void goTo(int i) => update({
    'index': (i % list.length + list.length) % list.length,
    'progress': 0,
    'startedAt': playing ? DateTime.now().millisecondsSinceEpoch : 0,
  });

  return Row(
    children: [
      Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(accent, Colors.black, 0.4)!, accent],
          ),
        ),
        child: Icon(Icons.music_note, color: _onColor(accent)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(fg, 16, FontWeight.w800),
            ),
            Text(
              artist.isEmpty ? 'Unknown artist' : artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(muted, 13),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress / _trackSeconds,
                minHeight: 5,
                backgroundColor: fg.withValues(alpha: 0.12),
                color: accent,
              ),
            ),
            Text(
              '${two(progress ~/ 60)}:${two(progress % 60)} / '
              '${two(_trackSeconds ~/ 60)}:${two(_trackSeconds % 60)}',
              style: _style(muted, 11),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.skip_previous_rounded, color: fg),
                  tooltip: 'Previous',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => goTo(index - 1),
                ),
                IconButton.filled(
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  tooltip: playing ? 'Pause' : 'Play',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => update(
                    playing
                        ? {
                            'playing': false,
                            'progress': progress,
                            'startedAt': 0,
                          }
                        : {
                            'playing': true,
                            'progress': progress >= _trackSeconds
                                ? 0
                                : progress,
                            'startedAt': DateTime.now().millisecondsSinceEpoch,
                          },
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.skip_next_rounded, color: fg),
                  tooltip: 'Next',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => goTo(index + 1),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _contacts(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
) {
  final contacts = cMaps(c, 'contacts');
  if (contacts.isEmpty) {
    return Center(
      child: Text('Add contacts in the editor.', style: _style(muted, 14)),
    );
  }
  String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : ''))
        .toUpperCase();
  }

  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final person in contacts.take(4))
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              final name = '${person['name'] ?? ''}';
              final phone = '${person['phone'] ?? ''}'.trim();
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      phone.isEmpty
                          ? 'Add a phone number for $name in the editor.'
                          : 'Call $name: $phone',
                    ),
                  ),
                );
            },
            child: Column(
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
                      colors: [Color.lerp(accent, Colors.white, 0.3)!, accent],
                    ),
                  ),
                  child: Text(
                    initials('${person['name'] ?? ''}'),
                    style: TextStyle(
                      color: _onColor(accent),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${person['name'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _style(fg, 12, FontWeight.w800),
                ),
                if ('${person['phone'] ?? ''}'.trim().isNotEmpty)
                  Text(
                    '${person['phone']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(muted, 10),
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}

const _shortcutIcons = [
  Icons.phone,
  Icons.map,
  Icons.photo_camera,
  Icons.edit_note,
  Icons.mail,
  Icons.music_note,
  Icons.shopping_bag,
  Icons.fitness_center,
];

Widget _shortcuts(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
) {
  final apps = cStrings(c, 'apps');
  final shown = apps.isEmpty ? ['Phone'] : apps;
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (var i = 0; i < shown.length && i < 4; i++)
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Opening ${shown[i]}…'))),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Color.lerp(accent, Colors.black, i * 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _shortcutIcons[i % _shortcutIcons.length],
                    color: _onColor(accent),
                    size: 22,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  shown[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _style(fg, 11, FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

Widget _expenses(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  _Update update,
) {
  final expenses = cMaps(c, 'expenses');
  final totals = expenseTotals(expenses, DateTime.now());
  final currency = cStr(c, 'currency', '₦');
  final maxBar = totals.last7.fold<double>(1, math.max);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Today', style: _style(muted, 12)),
                Text(
                  formatMoney(totals.today, currency),
                  style: _style(fg, 26, FontWeight.w900),
                ),
                Text(
                  'This week ${formatMoney(totals.week, currency)}',
                  style: _style(muted, 12),
                ),
              ],
            ),
          ),
          IconButton.filled(
            icon: const Icon(Icons.add),
            tooltip: 'Add expense',
            onPressed: () => _addExpenseDialog(context, c, update),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 34,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final v in totals.last7)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: v > 0 ? accent : fg.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SizedBox(height: v > 0 ? 34 * (v / maxBar) : 4),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

Future<void> _addExpenseDialog(
  BuildContext context,
  ContentMap c,
  _Update update,
) async {
  final label = TextEditingController();
  final amount = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add expense'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: label,
            decoration: const InputDecoration(labelText: 'What was it?'),
          ),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Add'),
        ),
      ],
    ),
  );
  final value = double.tryParse(amount.text.trim());
  final labelText = label.text.trim();
  label.dispose();
  amount.dispose();
  if (ok == true && (value == null || value <= 0 || !value.isFinite)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Enter an amount above zero')),
        );
    }
    return;
  }
  if (ok == true && value != null && value > 0) {
    update({
      'expenses': [
        ...cMaps(c, 'expenses'),
        {
          'label': labelText.isEmpty ? 'Expense' : labelText,
          'amount': value,
          'date': DateTime.now().toIso8601String(),
        },
      ],
    });
  }
}

Widget _steps(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool wide,
  _Update update,
) {
  final steps = cNum(c, 'steps').round().clamp(0, 1000000);
  final goal = cNum(c, 'goal', 8000).round().clamp(1, 1000000);
  final left = goal - steps;
  return Row(
    children: [
      _Ring(
        fraction: steps / goal,
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: steps >= 1000
            ? '${(steps / 1000).toStringAsFixed(1)}k'
            : '$steps',
        fg: fg,
        labelSize: 16,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$steps steps', style: _style(fg, 18, FontWeight.w800)),
            Text(
              left > 0 ? '$left to the $goal goal' : 'Goal reached 🎉',
              style: _style(muted, 13),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton.outlined(
                  icon: const Icon(Icons.remove),
                  tooltip: 'Remove 100 steps',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => update({'steps': math.max(0, steps - 100)}),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  icon: const Icon(Icons.add),
                  tooltip: 'Add 100 steps',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => update({'steps': steps + 100}),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _sunMoon(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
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

  final rise = parseTime(cStr(c, 'sunrise', '06:24'), 6.4);
  final set = parseTime(cStr(c, 'sunset', '18:41'), 18.68);
  final hour = now.hour + now.minute / 60;
  final progress = set > rise
      ? ((hour - rise) / (set - rise)).clamp(0.0, 1.0)
      : 0.5;
  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        children: [
          Icon(Icons.nights_stay_outlined, color: accent, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${phase.name} · ${(phase.illumination * 100).round()}% lit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(fg, 14, FontWeight.w800),
            ),
          ),
        ],
      ),
      SizedBox(
        height: 48,
        width: double.infinity,
        child: CustomPaint(
          painter: _ArcPainter(accent, fg.withValues(alpha: 0.2), progress),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Rise ${cStr(c, 'sunrise', '06:24')}',
            style: _style(muted, 12, FontWeight.w800),
          ),
          Text(
            'Set ${cStr(c, 'sunset', '18:41')}',
            style: _style(fg, 12, FontWeight.w800),
          ),
        ],
      ),
    ],
  );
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

/// Search face: typing + submit searches the widget catalog and
/// opens the matching widget's editor. (No web launcher dependency
/// is bundled, so it searches inside the app — for real.)
class _SearchFace extends StatefulWidget {
  const _SearchFace({
    required this.hint,
    required this.fg,
    required this.accent,
    required this.onLight,
  });
  final String hint;
  final Color fg;
  final Color accent;
  final bool onLight;

  @override
  State<_SearchFace> createState() => _SearchFaceState();
}

class _SearchFaceState extends State<_SearchFace> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return;
    final matches = kWidgetCatalog
        .where(
          (d) =>
              d.name.toLowerCase().contains(q) ||
              d.tagline.toLowerCase().contains(q) ||
              d.category.label.toLowerCase().contains(q),
        )
        .toList();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Results for “$query”'),
        content: SizedBox(
          width: double.maxFinite,
          child: matches.isEmpty
              ? const Text('No widgets match. Try “clock”, “photo” or “tasks”.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: matches.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: Icon(matches[i].icon),
                    title: Text(matches[i].name),
                    subtitle: Text(matches[i].tagline),
                    onTap: () {
                      Navigator.pop(dialogContext);
                      unawaited(context.push('/editor/${matches[i].id}'));
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: widget.onLight
                ? const Color(0xFFF4EFE6)
                : const Color(0xFF0E0F12),
            borderRadius: BorderRadius.circular(27),
            border: Border.all(color: widget.fg.withValues(alpha: 0.12)),
          ),
          child: Row(
            children: [
              Icon(Icons.search, color: widget.accent),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    color: widget.fg,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      color: widget.fg.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onSubmitted: _submit,
                ),
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward, color: widget.accent),
                tooltip: 'Search',
                visualDensity: VisualDensity.compact,
                onPressed: () => _submit(_controller.text),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Searches this app\'s widgets and opens the editor.',
          style: _style(widget.fg.withValues(alpha: 0.6), 11),
        ),
      ],
    );
  }
}

Widget _slideshow(ContentMap c, Color fg, Color accent, _Update update) {
  final urls = cStrings(c, 'urls');
  final captions = cStrings(c, 'captions');
  final count = math.max(urls.length, 1);
  final index = cNum(c, 'index').toInt() % count;
  final gradients = [
    const [Color(0xFF1E3A4C), Color(0xFF0E8A86)],
    const [Color(0xFFF2C14E), Color(0xFFE4572E)],
    const [Color(0xFF3A2E14), Color(0xFFF0A202)],
    const [Color(0xFF14332E), Color(0xFF57A773)],
  ];
  return InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: () => update({'index': (index + 1) % count}),
    child: Stack(
      fit: StackFit.expand,
      children: [
        _photoBox(
          index < urls.length ? urls[index] : '',
          index < captions.length ? captions[index] : '',
          gradients[index % gradients.length],
        ),
        Positioned(
          right: 10,
          top: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '${index + 1}/$count · tap for next',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _fallback(WidgetDesign design, Color fg, Color accent, Color muted) {
  return Row(
    children: [
      Icon(design.icon, color: accent, size: 32),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(design.name, style: _style(fg, 16, FontWeight.w800)),
            Text(design.tagline, style: _style(muted, 13)),
          ],
        ),
      ),
    ],
  );
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.fraction,
    required this.color,
    required this.track,
    required this.label,
    required this.fg,
    this.labelSize = 18,
    this.size = 86,
    this.icon,
  });
  final double fraction;
  final Color color;
  final Color track;
  final String label;
  final Color fg;
  final double labelSize;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(fraction, color, track),
        child: Center(
          child: icon != null
              ? Icon(icon, color: fg, size: size * 0.42)
              : Text(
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
      ..strokeWidth = size.width < 60 ? 6 : 10
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    canvas.drawArc(
      rect.deflate(6),
      0,
      math.pi * 2,
      false,
      stroke..color = track,
    );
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
      old.fraction != fraction || old.color != color || old.track != track;
}
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
