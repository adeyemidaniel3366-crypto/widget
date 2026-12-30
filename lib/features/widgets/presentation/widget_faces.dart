import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:material_ui/material_ui.dart';

import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../../../core/platform/device_data.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import '../domain/widget_content.dart';
import 'device_pickers.dart';
import 'device_sources.dart';
import 'faces/clock_faces.dart';
import 'faces/face_shared.dart';
import 'faces/glance_faces.dart';
import 'faces/media_faces.dart';
import 'faces/productivity_faces.dart';
import 'faces/sky.dart';
import 'faces/system_faces.dart';
import 'faces/wellbeing_faces.dart';

export 'faces/face_shared.dart' show ContentChanged, PhotoShape;

/// The face a widget has on a home screen — live and interactive.
/// Content comes from the editor inputs in [WidgetConfig.content].
Widget buildWidgetFace({
  required WidgetDesign design,
  required WidgetConfig config,
  required Color fg,
  required Color accent,
  required bool onLight,
  bool contentColour = false,
  ContentChanged? onContentChanged,
}) => _FaceHost(
  design: design,
  config: config,
  fg: fg,
  accent: accent,
  onLight: onLight,
  contentColour: contentColour,
  onContentChanged: onContentChanged,
);

/// Faces that own the whole card, edge to edge. [WidgetPreview] gives
/// these no padding; [_FaceHostState._card] puts it back.
const kEdgeToEdge = {
  'weather_now',
  'sun_moon',
  'now_playing',
  'photo_frame',
  'photo_slideshow',
  'pinned_note',
};

const _ticking = {
  'stacked_clock',
  'today_glance',
  'month_calendar',
  'countdown',
  'quick_toggles',
  'world_clock',
  'pomodoro',
  'photo_slideshow',
  'sun_moon',
  'water_tracker',
  'year_progress',
  'agenda',
};

class _FaceHost extends ConsumerStatefulWidget {
  const _FaceHost({
    required this.design,
    required this.config,
    required this.fg,
    required this.accent,
    required this.onLight,
    required this.contentColour,
    this.onContentChanged,
  });
  final WidgetDesign design;
  final WidgetConfig config;
  final Color fg;
  final Color accent;
  final bool onLight;

  /// Whether the face may paint the card itself (a sky, an album
  /// cover). Off when the user picked a colour or wants glass.
  final bool contentColour;
  final ContentChanged? onContentChanged;

  @override
  ConsumerState<_FaceHost> createState() => _FaceHostState();
}

class _FaceHostState extends ConsumerState<_FaceHost>
    with WidgetsBindingObserver {
  /// Latest value of a device source. Null while loading, and when
  /// there is no [ProviderScope] above (bare previews/tests), so the
  /// face shows its unavailable state instead of throwing.
  T? _live<T>(ProviderListenable<AsyncValue<T?>> source) {
    try {
      return ref.watch(source).value;
    } on StateError {
      return null;
    }
  }

  bool _loading(ProviderListenable<AsyncValue<Object?>> source) {
    try {
      return ref.watch(source).isLoading;
    } on StateError {
      return false;
    }
  }

  /// How often this face re-reads the phone while it is on screen.
  Duration? get _refreshInterval => switch (widget.design.id) {
    'now_playing' => const Duration(seconds: 1),
    'quick_toggles' || 'battery_ring' => const Duration(seconds: 30),
    'steps_activity' => const Duration(seconds: 30),
    'today_glance' ||
    'month_calendar' ||
    'agenda' => const Duration(minutes: 5),
    'weather_now' || 'sun_moon' => const Duration(minutes: 15),
    _ => null,
  };

  /// Re-reads only what this face shows. The old value stays up until
  /// the new one arrives, so nothing flickers.
  void _refresh() {
    if (!mounted) return;
    switch (widget.design.id) {
      case 'now_playing':
        ref.invalidate(deviceMediaProvider);
      case 'quick_toggles':
        ref.invalidate(deviceInfoProvider);
        ref.invalidate(deviceSystemTogglesProvider);
      case 'battery_ring':
        ref.invalidate(deviceInfoProvider);
      case 'steps_activity':
        ref.invalidate(deviceAccessProvider);
        ref.invalidate(deviceStepsProvider);
      case 'today_glance':
        ref.invalidate(deviceAccessProvider);
        ref.invalidate(deviceCalendarProvider);
        ref.invalidate(weatherProvider(''));
      case 'month_calendar' || 'agenda':
        ref.invalidate(deviceCalendarProvider);
      case 'weather_now':
        ref.invalidate(deviceAccessProvider);
        ref.invalidate(weatherProvider(cStr(_content, 'place')));
      case 'sun_moon':
        ref.invalidate(deviceAccessProvider);
    }
  }

  void _connect(DeviceAccess access) =>
      unawaited(connectDevice(context, ref, access));

  Future<void> _choosePhotos({int max = 1}) async {
    final paths = await choosePhotos(context, max: max);
    if (!mounted || paths.isEmpty) return;
    _update(
      max == 1
          ? {'url': paths.first}
          : {'urls': paths, 'captions': <String>[], 'index': 0},
    );
  }

  Future<void> _chooseContact() async {
    final person = await chooseContact(context);
    if (!mounted || person == null) return;
    _update({
      'contacts': [
        {'name': person.name, 'phone': person.phone},
      ],
    });
  }

  Future<void> _chooseApps() async {
    final apps = await chooseApps(context, savedShortcuts(_content));
    if (!mounted || apps == null) return;
    _update({
      'apps': [for (final a in apps) a.label],
      'packages': [for (final a in apps) a.packageName],
    });
  }

  Future<void> _mediaCommand(String command) async {
    await DeviceDataBridge.sendMediaKey(command);
    if (mounted) ref.invalidate(deviceMediaProvider);
  }

  Future<void> _openMusic() async {
    final opened = await DeviceDataBridge.openMusicApp();
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('No music app was found on this phone.')),
      );
  }

  Future<void> _openSettings(String panel) async {
    final opened = await DeviceDataBridge.openSystemSettings(panel);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Opens your phone’s settings in the Android app.'),
        ),
      );
  }

  ({double lat, double lon, double tz, String name})? _solarPlace() {
    final city = cStr(_content, 'place');
    final preset = kSolarCities[city];
    if (preset != null) {
      final offsets = _live(zoneOffsetsProvider) ?? const <String, int>{};
      return (
        lat: preset.lat,
        lon: preset.lon,
        tz: kCityZones.containsKey(city)
            ? cityOffsetMinutes(city, offsets) / 60
            : preset.tz,
        name: city,
      );
    }
    final here = _live(deviceLocationProvider);
    if (here == null) return null;
    return (
      lat: here.lat,
      lon: here.lon,
      tz: DateTime.now().timeZoneOffset.inMinutes / 60,
      name: here.name ?? 'Current location',
    );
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
      'pomodoro' => const Duration(seconds: 1),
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

  void _restartDeviceTimer() {
    _deviceTimer?.cancel();
    _deviceTimer = null;
    final interval = _refreshInterval;
    if (interval == null) return;
    _deviceTimer = Timer.periodic(interval, (_) {
      // Screens behind the current tab stay mounted; leave them alone.
      if (mounted && TickerMode.valuesOf(context).enabled) _refresh();
    });
  }

  /// Coming back from a permission, settings or music screen is when
  /// device state has most likely changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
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
        _update(pomodoroFinished(_content));
        return;
      }
    }
    if (id == 'photo_slideshow') {
      if (MediaQuery.disableAnimationsOf(context)) return;
      final count = slideshowPhotos(_content).length;
      if (count > 1) {
        setState(
          () => _content = {
            ..._content,
            'index': (cNum(_content, 'index').toInt() + 1) % count,
          },
        );
      }
      return;
    }
    setState(() {});
  }

  bool _has(DeviceAccess access) =>
      _live(deviceAccessProvider)?.contains(access) ?? false;

  /// The user's own picks, or the phone's default apps until they pick.
  List<InstalledApp> _shortcuts() {
    final saved = savedShortcuts(_content);
    return saved.isNotEmpty ? saved : _live(defaultAppsProvider) ?? const [];
  }

  String _searchHint() {
    final hint = cStr(_content, 'hint').trim();
    // 'Search widgets…' was the default before it searched the phone.
    return hint.isEmpty || hint == 'Search widgets…'
        ? 'Search apps and web'
        : hint;
  }

  Widget _nowPlaying(Color fg, Color accent, Color muted, String size) {
    final media = _live(deviceMediaProvider) ?? const DeviceMediaState();
    final art = media.hasSession
        ? _live(
            deviceMediaArtProvider(
              '${media.app}|${media.title}|${media.artist}',
            ),
          )
        : null;
    // The cover, blurred and darkened, colours the whole card.
    final cover = widget.contentColour ? art : null;
    return _card(
      nowPlayingFace(
        cover == null ? fg : Sky.ink,
        accent,
        cover == null ? muted : Sky.inkMuted,
        size,
        media: media,
        art: art,
        onConnect: () => _connect(DeviceAccess.media),
        onOpenMusic: () => unawaited(_openMusic()),
        onCommand: (command) => unawaited(_mediaCommand(command)),
      ),
      cover == null
          ? null
          : RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Oversized, so the blur's soft edge falls outside.
                  Transform.scale(
                    scale: 1.4,
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Image.memory(
                        cover,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const ColoredBox(color: Color(0xA8000000)),
                ],
              ),
            ),
    );
  }

  Widget _card(Widget child, [Widget? background]) => Stack(
    fit: StackFit.expand,
    children: [
      ?background,
      Padding(padding: const EdgeInsets.all(14), child: child),
    ],
  );

  /// Chosen photos fill the card; other crops and the empty state sit
  /// inside it.
  Widget _photo(Widget face, {required bool chosen}) =>
      chosen && cStr(_content, 'shape', 'rounded') == 'rounded'
      ? face
      : _card(face);

  Widget _weather(Color fg, Color accent, Color muted, String size) {
    final place = cStr(_content, 'place');
    final reading = _live(weatherProvider(place));
    final sky = widget.contentColour && reading != null;
    return _card(
      weatherNowFace(
        _content,
        sky ? Sky.ink : fg,
        sky ? Sky.sun : accent,
        sky ? Sky.inkMuted : muted,
        size,
        reading: reading,
        loading: _loading(weatherProvider(place)),
        locationOn: _has(DeviceAccess.location),
        onConnectLocation: () => _connect(DeviceAccess.location),
        onRetry: _refresh,
      ),
      sky
          ? DecoratedBox(
              decoration: skyDecoration(
                Sky.forWeather(reading.condition, isDay: reading.isDay),
              ),
            )
          : null,
    );
  }

  Widget _sunMoon(
    Color fg,
    Color accent,
    Color muted,
    String size,
    DateTime now,
  ) {
    final place = _solarPlace();
    final sky = widget.contentColour && place != null;
    final there = place == null
        ? now
        : now.toUtc().add(Duration(minutes: (place.tz * 60).round()));
    return _card(
      sunMoonFace(
        sky ? Sky.ink : fg,
        sky ? Sky.sun : accent,
        sky ? Sky.inkMuted : muted,
        size,
        now,
        place: place,
        locationOn: _has(DeviceAccess.location),
        onConnectLocation: () => _connect(DeviceAccess.location),
        onRetry: _refresh,
      ),
      sky
          ? DecoratedBox(
              decoration: skyDecoration(Sky.at(there.hour + there.minute / 60)),
            )
          : null,
    );
  }

  /// Buttons on a face follow the widget's own colours, not the app's:
  /// a dark card in a light app still gets light outlines.
  Widget _buttons(Widget face) {
    final fg = widget.fg;
    final accent = widget.accent;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: accent,
          onPrimary: onColor(accent),
          secondaryContainer: accent,
          onSecondaryContainer: onColor(accent),
          onSurface: fg,
          onSurfaceVariant: fg,
          outline: fg.withValues(alpha: 0.4),
          outlineVariant: fg.withValues(alpha: 0.4),
        ),
      ),
      child: face,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.fg;
    final accent = widget.accent;
    final muted = fg.withValues(alpha: 0.68);
    final size = widget.config.size;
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
        events: _live(deviceCalendarProvider),
        weather: _live(weatherProvider('')),
        locationOn: _has(DeviceAccess.location),
        onConnectCalendar: () => _connect(DeviceAccess.calendar),
        onConnectLocation: () => _connect(DeviceAccess.location),
      ),
      'month_calendar' => monthCalendarFace(
        c,
        fg,
        accent,
        muted,
        size,
        now,
        events: _live(deviceCalendarProvider),
        onConnectCalendar: () => _connect(DeviceAccess.calendar),
      ),
      'weather_now' => _weather(fg, accent, muted, size),
      'battery_ring' => batteryRingFace(
        c,
        fg,
        accent,
        muted,
        size,
        _live(deviceInfoProvider) ?? DeviceInfo.unavailable,
      ),
      'tasks' => tasksFace(c, fg, accent, muted, size, _update),
      'pinned_note' => pinnedNoteFace(c, size),
      'daily_quote' => dailyQuoteFace(c, fg, accent, muted, size, _update, now),
      'photo_frame' => _photo(
        photoFrameFace(c, fg, onChoose: () => unawaited(_choosePhotos())),
        chosen: cStr(c, 'url').trim().isNotEmpty,
      ),
      'countdown' => countdownFace(c, fg, accent, muted, size, now),
      'quick_toggles' => quickTogglesFace(
        c,
        fg,
        accent,
        muted,
        widget.onLight,
        size,
        now,
        _live(deviceInfoProvider) ?? DeviceInfo.unavailable,
        systemToggles:
            _live(deviceSystemTogglesProvider) ?? const DeviceSystemToggles(),
        onOpenSettings: (panel) => unawaited(_openSettings(panel)),
      ),
      'habit_streak' => _buttons(
        habitStreakFace(c, fg, accent, muted, size, _update, now),
      ),
      'world_clock' => worldClockFace(
        c,
        fg,
        accent,
        muted,
        size,
        now,
        zoneOffsets: _live(zoneOffsetsProvider) ?? const {},
        sky: widget.contentColour,
      ),
      'pomodoro' => _buttons(pomodoroFace(c, fg, accent, muted, size, _update)),
      'now_playing' => _nowPlaying(fg, accent, muted, size),
      'favourite_contacts' => favouriteContactsFace(
        context,
        c,
        fg,
        accent,
        muted,
        size,
        onChoose: () => unawaited(_chooseContact()),
      ),
      'app_shortcuts' => appShortcutsFace(
        context,
        fg,
        accent,
        muted,
        size,
        shown: _shortcuts(),
        onChoose: () => unawaited(_chooseApps()),
      ),
      'expense_snapshot' => _buttons(
        expenseSnapshotFace(context, c, fg, accent, muted, size, _update),
      ),
      'steps_activity' => stepsActivityFace(
        c,
        fg,
        accent,
        muted,
        size,
        steps: _live(deviceStepsProvider),
        activityOn: _has(DeviceAccess.activity),
        loading: _loading(deviceStepsProvider),
        onConnect: () => _connect(DeviceAccess.activity),
        onRetry: _refresh,
      ),
      'sun_moon' => _sunMoon(fg, accent, muted, size, now),
      'search_bar' => SearchFace(
        hint: _searchHint(),
        fg: fg,
        accent: accent,
        onLight: widget.onLight,
        size: size,
      ),
      'photo_slideshow' => _photo(
        photoSlideshowFace(
          c,
          fg,
          _update,
          onChoose: () => unawaited(_choosePhotos(max: kMaxSlides)),
        ),
        chosen: slideshowPhotos(c).isNotEmpty,
      ),
      'water_tracker' => waterTrackerFace(
        c,
        fg,
        accent,
        muted,
        size,
        _update,
        now,
      ),
      'year_progress' => yearProgressFace(fg, accent, muted, size, now),
      'agenda' => agendaFace(
        fg,
        accent,
        muted,
        size,
        now,
        events: _live(deviceCalendarProvider),
        onConnect: () => _connect(DeviceAccess.calendar),
      ),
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
