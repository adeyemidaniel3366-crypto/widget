import 'dart:async';
import 'dart:convert';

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
import 'face_actions.dart';
import 'faces/action_faces.dart';
import 'faces/face_shared.dart';
import 'faces/note_faces.dart';
import 'faces/time_faces.dart';

export 'faces/face_shared.dart' show ContentChanged, PhotoShape;

/// What a widget shows on the home screen, drawn the same way, and live:
/// taps on it work here too.
/// Content comes from the editor inputs in [WidgetConfig.content].
Widget buildWidgetFace({
  required WidgetDesign design,
  required WidgetConfig config,
  required Color fg,
  required Color accent,
  required String size,
  ContentChanged? onContentChanged,
}) => _FaceHost(
  design: design,
  config: config,
  fg: fg,
  accent: accent,
  size: size,
  onContentChanged: onContentChanged,
);

const _ticking = {
  'stacked_clock',
  'today_glance',
  'month_calendar',
  'countdown',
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
    required this.size,
    this.onContentChanged,
  });
  final WidgetDesign design;
  final WidgetConfig config;
  final Color fg;
  final Color accent;
  final String size;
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
    setState(() {});
  }

  bool _has(DeviceAccess access) =>
      _live(deviceAccessProvider)?.contains(access) ?? false;

  /// The user's own picks, or the phone's default apps until they pick.
  List<InstalledApp> _shortcuts() {
    final saved = savedShortcuts(_content);
    return saved.isNotEmpty ? saved : _live(defaultAppsProvider) ?? const [];
  }

  Future<void> _toggleTorch(bool on) async {
    final changed = await DeviceDataBridge.toggleTorch(on);
    if (!mounted) return;
    if (changed) {
      ref.invalidate(deviceSystemTogglesProvider);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('The torch works in the Android app.')),
      );
  }

  Widget _nowPlaying(Face f) {
    final media = _live(deviceMediaProvider) ?? const DeviceMediaState();
    return nowPlayingFace(
      f,
      media: media,
      art: media.hasSession
          ? _live(
              deviceMediaArtProvider(
                '${media.app}|${media.title}|${media.artist}',
              ),
            )
          : null,
      onConnect: () => _connect(DeviceAccess.media),
      onOpenMusic: () => unawaited(_openMusic()),
      onCommand: (command) => unawaited(_mediaCommand(command)),
    );
  }

  Widget _weather(Face f) {
    final source = weatherProvider(cStr(_content, 'place'));
    return weatherNowFace(
      f,
      reading: _live(source),
      loading: _loading(source),
      locationOn: _has(DeviceAccess.location),
      onConnectLocation: () => _connect(DeviceAccess.location),
      onRetry: _refresh,
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = Face(
      content: _content,
      fg: widget.fg,
      accent: widget.accent,
      size: widget.size,
    );
    final now = DateTime.now();
    return switch (widget.design.id) {
      'stacked_clock' => stackedClockFace(f, now),
      'today_glance' => todayGlanceFace(
        f,
        now,
        events: _live(deviceCalendarProvider),
        weather: _live(weatherProvider('')),
        onConnectCalendar: () => _connect(DeviceAccess.calendar),
      ),
      'month_calendar' => monthCalendarFace(
        f,
        now,
        events: _live(deviceCalendarProvider),
        onConnectCalendar: () => _connect(DeviceAccess.calendar),
      ),
      'weather_now' => _weather(f),
      'battery_ring' => batteryRingFace(
        f,
        _live(deviceInfoProvider) ?? DeviceInfo.unavailable,
      ),
      'tasks' => tasksFace(f, _update),
      'pinned_note' => pinnedNoteFace(f),
      'daily_quote' => dailyQuoteFace(
        f,
        now,
        onNext: () => _update({'index': cNum(_content, 'index').toInt() + 1}),
      ),
      'photo_frame' => photoFace(
        f,
        url: cStr(_content, 'url'),
        caption: cStr(_content, 'caption'),
        onChoose: () => unawaited(_choosePhotos()),
      ),
      'countdown' => countdownFace(f, now),
      'quick_toggles' => quickTogglesFace(
        f,
        _live(deviceInfoProvider) ?? DeviceInfo.unavailable,
        torch: _live(deviceSystemTogglesProvider)?.torch ?? false,
        wifi: _live(deviceSystemTogglesProvider)?.wifi ?? false,
        bluetooth: _live(deviceSystemTogglesProvider)?.bluetooth ?? false,
        data: _live(deviceSystemTogglesProvider)?.data ?? false,
        location: _live(deviceSystemTogglesProvider)?.location ?? false,
        onTorch: () => unawaited(
          _toggleTorch(!(_live(deviceSystemTogglesProvider)?.torch ?? false)),
        ),
        onOpenSettings: (panel) => unawaited(_openSettings(panel)),
      ),
      'habit_streak' => habitStreakFace(f, now, _update),
      'world_clock' => worldClockFace(
        f,
        now,
        zoneOffsets: _live(zoneOffsetsProvider) ?? const {},
      ),
      'pomodoro' => pomodoroFace(f, now, _update),
      'now_playing' => _nowPlaying(f),
      'favourite_contacts' => favouriteContactsFace(
        f,
        onChoose: () => unawaited(_chooseContact()),
        onOpen: (name, phone) => showContactSheet(context, name, phone),
      ),
      'app_shortcuts' => appShortcutsFace(
        f,
        shown: _shortcuts(),
        onChoose: () => unawaited(_chooseApps()),
        onOpen: (app) => unawaited(openShortcut(context, app)),
      ),
      'expense_snapshot' => expenseSnapshotFace(
        f,
        now,
        onAdd: () => unawaited(addExpenseDialog(context, _content, _update)),
      ),
      'steps_activity' => stepsActivityFace(
        f,
        steps: _live(deviceStepsProvider),
        activityOn: _has(DeviceAccess.activity),
        onConnect: () => _connect(DeviceAccess.activity),
        onRetry: _refresh,
      ),
      'sun_moon' => sunMoonFace(
        f,
        now,
        place: _solarPlace(),
        locationOn: _has(DeviceAccess.location),
        onConnectLocation: () => _connect(DeviceAccess.location),
        onRetry: _refresh,
      ),
      'search_bar' => searchBarFace(
        f,
        onSearch: () => showPhoneSearch(context, f.content),
        onVoice:
            cBool(f.content, 'mic', true) &&
                (ref.watch(canVoiceSearchProvider).value ?? false)
            ? () => DeviceDataBridge.isAndroid
                  ? unawaited(DeviceDataBridge.openVoiceSearch())
                  : showPhoneSearch(context, f.content)
            : null,
      ),
      'photo_slideshow' => photoSlideshowFace(
        f,
        now,
        _update,
        onChoose: () => unawaited(_choosePhotos(max: kMaxSlides)),
      ),
      'water_tracker' => waterTrackerFace(f, now, _update),
      'year_progress' => yearProgressFace(f, now),
      'agenda' => agendaFace(
        f,
        now,
        events: _live(deviceCalendarProvider),
        onConnect: () => _connect(DeviceAccess.calendar),
      ),
      _ => Prompt(
        f,
        widget.design.icon,
        widget.design.name,
        widget.design.tagline,
      ),
    };
  }
}
