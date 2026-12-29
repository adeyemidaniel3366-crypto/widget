import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../../../core/platform/device_data.dart';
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

  /// Current device info, or the unavailable snapshot when this face
  /// does not use it — or when there is no [ProviderScope] above it
  /// (bare previews/tests pump faces without one; the face must show
  /// its unavailable state instead of throwing).
  DeviceInfo _deviceInfoOrUnavailable() {
    if (!_usesDeviceInfo) return DeviceInfo.unavailable;
    try {
      return ref.watch(deviceInfoProvider).value ?? DeviceInfo.unavailable;
    } on StateError {
      return DeviceInfo.unavailable;
    }
  }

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
    final size = widget.config.size;
    final device = _deviceInfoOrUnavailable();
    final c = _content;
    final now = DateTime.now();
    return switch (widget.design.id) {
      'stacked_clock' => stackedClockFace(c, fg, accent, muted, size, now),
      'today_glance' => todayGlanceFace(
        c,
        fg,
        accent,
        muted,
        size,
        now,
        calendarEvent: ref.watch(deviceCalendarEventProvider).value,
      ),
      'month_calendar' => monthCalendarFace(c, fg, accent, muted, size, now),
      'weather_now' => weatherNowFace(c, fg, accent, muted, size),
      'battery_ring' => batteryRingFace(c, fg, accent, muted, size, device),
      'tasks' => tasksFace(c, fg, accent, muted, size, _update),
      'pinned_note' => pinnedNoteFace(c, size),
      'daily_quote' => dailyQuoteFace(c, fg, accent, muted, size, _update, now),
      'photo_frame' => photoFrameFace(c),
      'countdown' => countdownFace(c, fg, accent, muted, size, now),
      'quick_toggles' => quickTogglesFace(
        c,
        fg,
        accent,
        muted,
        widget.onLight,
        size,
        _update,
        now,
        device,
        systemToggles:
            ref.watch(deviceSystemTogglesProvider).value ??
            const DeviceSystemToggles(),
        onSettingsChanged: () => ref.invalidate(deviceSystemTogglesProvider),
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
      'now_playing' => nowPlayingFace(
        c,
        fg,
        accent,
        muted,
        size,
        _update,
        deviceMedia:
            ref.watch(deviceMediaProvider).value ?? const DeviceMediaState(),
        onMediaAction: () => ref.invalidate(deviceMediaProvider),
      ),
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
        deviceSteps: ref.watch(deviceStepsProvider).value,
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

Widget _fallback(WidgetDesign design, Color fg, Color accent, Color muted) =>
    Row(
      children: [
        Icon(design.icon, color: accent, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(design.name, style: faceStyle(fg, 16, FontWeight.w800)),
              Text(design.tagline, style: faceStyle(muted, 13)),
            ],
          ),
        ),
      ],
    );
