import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../../../core/platform/device_data.dart';
import '../../../core/platform/platform_actions.dart';
import '../../../core/weather/open_meteo_weather_service.dart';

import '../domain/widget_content.dart';
import 'widget_faces.dart';

/// The editor's "Content" section: the inputs each widget needs for
/// what it displays. Every change updates the live preview at once
/// and is saved into WidgetConfig.content.
class ContentEditor extends ConsumerStatefulWidget {
  const ContentEditor({
    super.key,
    required this.widgetId,
    required this.content,
    required this.onChanged,
  });

  final String widgetId;

  /// Merged content (defaults + saved), so fields start filled.
  final ContentMap content;
  final void Function(ContentMap patch) onChanged;

  @override
  ConsumerState<ContentEditor> createState() => _ContentEditorState();
}

class _ContentEditorState extends ConsumerState<ContentEditor> {
  final _expenseLabel = TextEditingController();
  final _expenseAmount = TextEditingController();

  @override
  void dispose() {
    _expenseLabel.dispose();
    _expenseAmount.dispose();
    super.dispose();
  }

  ContentMap get c => widget.content;
  void set(String key, Object? value) => widget.onChanged({key: value});

  @override
  Widget build(BuildContext context) {
    final children = switch (widget.widgetId) {
      'stacked_clock' => [
        _switch(
          '24-hour clock',
          cBool(c, 'hour24', true),
          (v) => set('hour24', v),
        ),
        _switch(
          'Show seconds',
          cBool(c, 'showSeconds', true),
          (v) => set('showSeconds', v),
        ),
        _switch(
          'Show week number',
          cBool(c, 'showWeek'),
          (v) => set('showWeek', v),
        ),
      ],
      'today_glance' => [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.event_available_outlined, size: 18),
            label: const Text('Sync device calendar'),
            onPressed: () async {
              final ok = await DeviceDataBridge.requestCalendarPermission();
              if (!context.mounted) return;
              if (ok) {
                ref.invalidate(deviceCalendarEventProvider);
              } else {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Calendar sync is available on Android with permission.',
                      ),
                    ),
                  );
              }
            },
          ),
        ),
        _text('Next event', cStr(c, 'event'), (v) => set('event', v)),
        _text('Event time', cStr(c, 'eventTime'), (v) => set('eventTime', v)),
        _text(
          'Temperature °',
          cStr(c, 'temp'),
          (v) => set('temp', v),
          number: true,
        ),
      ],
      'month_calendar' => [_calendarEditor()],
      'weather_now' => [
        Row(
          children: [
            Expanded(
              child: _Note(
                cStr(c, 'source') == 'open-meteo'
                    ? 'Showing live weather from Open-Meteo. You can also edit values below.'
                    : 'Fetch live weather for your city, or type values manually.',
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.my_location, size: 18),
              label: const Text('GPS'),
              onPressed: () async {
                final ok = await DeviceDataBridge.requestLocationPermission();
                final loc = ok
                    ? await DeviceDataBridge.getDeviceLocation()
                    : null;
                if (!context.mounted) return;
                if (loc == null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Device location unavailable — type city or use Fetch live.',
                        ),
                      ),
                    );
                  return;
                }
                final service = ref.read(weatherServiceProvider);
                final reading = service is OpenMeteoWeatherService
                    ? await service.fetchByCoordinates(loc.lat, loc.lon)
                    : await service.current();
                if (!context.mounted || reading == null) return;
                final unit = cStr(c, 'unit', 'C').toUpperCase() == 'F'
                    ? 'F'
                    : 'C';
                int convert(double cVal) =>
                    unit == 'F' ? (cVal * 9 / 5 + 32).round() : cVal.round();
                final detailed = reading is DetailedWeatherReading
                    ? reading
                    : null;
                widget.onChanged({
                  'city': reading.place ?? 'Current location',
                  'temp': '${convert(reading.temperatureC)}',
                  'condition': reading.condition,
                  if (detailed != null) ...{
                    'high': '${convert(detailed.highC)}',
                    'low': '${convert(detailed.lowC)}',
                  },
                  'source': 'open-meteo',
                });
              },
            ),
            const SizedBox(width: 6),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.cloud_download_outlined, size: 18),
              label: const Text('Fetch live'),
              onPressed: () async {
                final service = ref.read(weatherServiceProvider);
                final city = cStr(c, 'city', 'Lagos');
                final reading = await service.current(manualCity: city);
                if (!context.mounted) return;
                if (reading == null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text('Could not fetch weather for "$city".'),
                      ),
                    );
                  return;
                }
                final unit = cStr(c, 'unit', 'C').toUpperCase() == 'F'
                    ? 'F'
                    : 'C';
                int convert(double cVal) =>
                    unit == 'F' ? (cVal * 9 / 5 + 32).round() : cVal.round();
                final detailed = reading is DetailedWeatherReading
                    ? reading
                    : null;
                widget.onChanged({
                  'city': reading.place ?? city,
                  'temp': '${convert(reading.temperatureC)}',
                  'condition': reading.condition,
                  if (detailed != null) ...{
                    'high': '${convert(detailed.highC)}',
                    'low': '${convert(detailed.lowC)}',
                    'hourly': [
                      for (final slot in detailed.hourly)
                        () {
                          final parts = slot.split('|');
                          final tC = double.tryParse(
                            parts.length > 1 ? parts[1] : '',
                          );
                          return tC == null
                              ? slot
                              : '${parts.first}|${convert(tC)}';
                        }(),
                    ],
                  },
                  'source': 'open-meteo',
                });
              },
            ),
          ],
        ),
        _choices(
          'Unit',
          const {'C': '°C', 'F': '°F'},
          cStr(c, 'unit', 'C'),
          (v) => set('unit', v),
        ),
        _text('City', cStr(c, 'city'), (v) => set('city', v)),
        _text(
          'Temperature °',
          cStr(c, 'temp'),
          (v) => set('temp', v),
          number: true,
        ),
        _text('Condition', cStr(c, 'condition'), (v) => set('condition', v)),
        Row(
          children: [
            Expanded(
              child: _text(
                'High °',
                cStr(c, 'high'),
                (v) => set('high', v),
                number: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                'Low °',
                cStr(c, 'low'),
                (v) => set('low', v),
                number: true,
              ),
            ),
          ],
        ),
        _text(
          'Hourly strip (4x4, one per line as “14:00 | 29”)',
          cStrings(c, 'hourly').join('\n'),
          (v) => set(
            'hourly',
            v.split('\n').where((e) => e.trim().isNotEmpty).toList(),
          ),
          maxLines: 4,
        ),
      ],
      'battery_ring' => [
        _deviceSection(batteryOnly: true),
        _switch(
          'Show time remaining',
          cBool(c, 'showRemaining', true),
          (v) => set('showRemaining', v),
        ),
        _switch(
          'Show charging state',
          cBool(c, 'showCharging', true),
          (v) => set('showCharging', v),
        ),
      ],
      'tasks' => [_tasksEditor()],
      'pinned_note' => [
        _text('Title', cStr(c, 'title'), (v) => set('title', v)),
        _text('Note text', cStr(c, 'body'), (v) => set('body', v), maxLines: 4),
        _choices(
          'Paper tint',
          const {
            'cream': 'Cream',
            'white': 'White',
            'kraft': 'Kraft',
            'slate': 'Slate',
          },
          cStr(c, 'paper', 'cream'),
          (v) => set('paper', v),
        ),
        _choices(
          'Text size',
          const {'small': 'Small', 'medium': 'Medium', 'large': 'Large'},
          cStr(c, 'textSize', 'medium'),
          (v) => set('textSize', v),
        ),
      ],
      'daily_quote' => [
        const _Note(
          'Rotates daily by default. Leave quote empty to use the daily '
          'quote, or type your own below.',
        ),
        _choices(
          'Quote typography',
          const {
            'serif': 'Editorial Serif',
            'sans': 'Clean Sans',
            'mono': 'Mono',
          },
          cStr(c, 'style', 'serif'),
          (v) => set('style', v),
        ),
        _text(
          'Your quote',
          cStr(c, 'quote'),
          (v) => set('quote', v),
          maxLines: 3,
        ),
        _text('Author', cStr(c, 'author'), (v) => set('author', v)),
      ],
      'photo_frame' => [
        _choices(
          'Crop shape',
          {for (final s in PhotoShape.values) s.name: s.label},
          cStr(c, 'shape', 'rounded'),
          (v) => set('shape', v),
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                'Image URL or local path',
                cStr(c, 'url'),
                (v) => set('url', v),
                validator: _urlValidator,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Pick'),
              onPressed: () async {
                final picked = await PlatformActions.pickImage();
                if (!context.mounted) return;
                if (picked != null && picked.isNotEmpty) {
                  set('url', picked);
                } else {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Photo picker is available in the Android app.',
                        ),
                      ),
                    );
                }
              },
            ),
          ],
        ),
        _text('Caption', cStr(c, 'caption'), (v) => set('caption', v)),
      ],
      'countdown' => [_countdownEditor()],
      'quick_toggles' => [
        const _Note(
          'Tap the tiles to change their saved preview state. They do not '
          'turn Android Wi-Fi, mobile data, Bluetooth or location on or off. '
          'Storage, battery, device, Android version and chip are read from '
          'your device when available.',
        ),
        _deviceSection(),
      ],
      'habit_streak' => [
        _text('Habit name', cStr(c, 'name'), (v) => set('name', v)),
        _slider(
          'Weekly goal (days)',
          cNum(c, 'goal', 5),
          1,
          7,
          (v) => set('goal', v.round()),
        ),
        const _Note('Use “Check in” on the preview to mark today done.'),
      ],
      'world_clock' => [
        const _Note(
          'City times use fixed standard UTC offsets. Daylight-saving changes '
          'are not applied.',
        ),
        _switch(
          '24-hour clock',
          cBool(c, 'hour24', true),
          (v) => set('hour24', v),
        ),
        _citiesEditor(),
      ],
      'pomodoro' => [
        _choices(
          'Quick presets',
          const {'15': '15 min', '25': '25 min', '50': '50 min'},
          '${cNum(c, 'minutes', 25).round()}',
          (v) {
            final mins = int.tryParse(v) ?? 25;
            widget.onChanged({
              'minutes': mins,
              'remaining': mins * 60,
              'running': false,
              'endsAt': 0,
            });
          },
        ),
        _slider(
          'Focus minutes',
          cNum(c, 'minutes', 25),
          5,
          90,
          (v) => widget.onChanged({
            'minutes': v.round(),
            'remaining': v.round() * 60,
            'running': false,
            'endsAt': 0,
          }),
        ),
        const _Note('Start, pause and reset from the preview itself.'),
      ],
      'now_playing' => [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.library_music_outlined, size: 18),
            label: const Text('Connect device music (Notification Access)'),
            onPressed: () async {
              final opened =
                  await DeviceDataBridge.openNotificationAccessSettings();
              if (!opened && context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Device media sync is available on Android.',
                      ),
                    ),
                  );
              } else {
                ref.invalidate(deviceMediaProvider);
              }
            },
          ),
        ),
        const _Note(
          'When Notification Access is granted on Android, this widget displays '
          'and controls your active music app. Otherwise it uses the sample playlist below.',
        ),
        _text(
          'Tracks',
          cStrings(c, 'tracks').join('\n'),
          (v) => set(
            'tracks',
            v.split('\n').where((t) => t.trim().isNotEmpty).toList(),
          ),
          maxLines: 4,
        ),
      ],
      'favourite_contacts' => [
        const _Note(
          'Pick contacts from your phone or type them below. Tap a contact on '
          'the widget to call, message, or copy their number.',
        ),
        _contactsEditor(),
      ],
      'app_shortcuts' => [_shortcutsEditor()],
      'expense_snapshot' => [_expensesEditor()],
      'steps_activity' => [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.directions_walk, size: 18),
            label: const Text('Sync device step sensor'),
            onPressed: () async {
              final ok = await DeviceDataBridge.requestActivityPermission();
              if (!context.mounted) return;
              if (ok) {
                ref.invalidate(deviceStepsProvider);
              } else {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Hardware step counter is available on Android.',
                      ),
                    ),
                  );
              }
            },
          ),
        ),
        _text(
          'Steps today (fallback)',
          '${cNum(c, 'steps').round()}',
          (v) => widget.onChanged({
            'steps': int.tryParse(v) ?? cNum(c, 'steps').round(),
            'stepsDate': todayKey(DateTime.now()),
          }),
          number: true,
        ),
        _text(
          'Daily goal',
          '${cNum(c, 'goal', 8000).round()}',
          (v) => set('goal', int.tryParse(v) ?? cNum(c, 'goal', 8000).round()),
          number: true,
        ),
        _text(
          'Active minutes',
          '${cNum(c, 'activeMinutes', 34).round()}',
          (v) => set(
            'activeMinutes',
            int.tryParse(v) ?? cNum(c, 'activeMinutes', 34).round(),
          ),
          number: true,
        ),
        const _Note(
          'The + / − buttons on the preview adjust by 100 and reset daily.',
        ),
      ],
      'sun_moon' => [
        const _Note(
          'Use device GPS or a city preset to compute today\'s sunrise & sunset:',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.my_location, size: 16),
              label: const Text('Device location'),
              onPressed: () async {
                final ok = await DeviceDataBridge.requestLocationPermission();
                final loc = ok
                    ? await DeviceDataBridge.getDeviceLocation()
                    : null;
                if (!context.mounted) return;
                if (loc == null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Location unavailable — pick a city preset below.',
                        ),
                      ),
                    );
                  return;
                }
                final tz = DateTime.now().timeZoneOffset.inMinutes / 60.0;
                final times = calculateSolarTimes(
                  DateTime.now(),
                  loc.lat,
                  loc.lon,
                  tz,
                );
                widget.onChanged({
                  'sunrise': times.sunrise,
                  'sunset': times.sunset,
                });
              },
            ),
            for (final entry in kSolarCities.entries)
              ActionChip(
                label: Text(entry.key),
                onPressed: () {
                  final times = calculateSolarTimes(
                    DateTime.now(),
                    entry.value.lat,
                    entry.value.lon,
                    entry.value.tz,
                  );
                  widget.onChanged({
                    'sunrise': times.sunrise,
                    'sunset': times.sunset,
                  });
                },
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _text(
                'Sunrise (HH:MM)',
                cStr(c, 'sunrise'),
                (v) => set('sunrise', v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                'Sunset (HH:MM)',
                cStr(c, 'sunset'),
                (v) => set('sunset', v),
              ),
            ),
          ],
        ),
        const _Note('Moon phase is worked out from today\'s date.'),
      ],
      'search_bar' => [
        _text('Hint text', cStr(c, 'hint'), (v) => set('hint', v)),
        const _Note(
          'Typing on the preview and submitting searches this app\'s '
          'widgets and opens the matching editor.',
        ),
      ],
      'photo_slideshow' => [_slideshowEditor()],
      _ => [const _Note('This widget has no content options.')],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final child in children) ...[child, const SizedBox(height: 12)],
      ],
    );
  }

  Widget _text(
    String label,
    String initial,
    ValueChanged<String> onChanged, {
    bool number = false,
    int maxLines = 1,
    String? Function(String)? validator,
  }) => _ContentField(
    label: label,
    initial: initial,
    onChanged: onChanged,
    number: number,
    maxLines: maxLines,
    validator: validator,
  );

  static String? _urlValidator(String v) =>
      v.trim().isEmpty || isValidImageUrl(v)
      ? null
      : 'Enter an http(s) image URL';

  static String? _phoneValidator(String v) =>
      isValidPhone(v) ? null : 'Enter a valid phone number';

  Widget _choices(
    String label,
    Map<String, String> options,
    String selected,
    ValueChanged<String> onSelected,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in options.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: selected == entry.key,
              onSelected: (_) => onSelected(entry.key),
            ),
        ],
      ),
    ],
  );

  Widget _calendarEditor() {
    final events = cMaps(c, 'events');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text('Note under the month', cStr(c, 'event'), (v) => set('event', v)),
        const SizedBox(height: 12),
        const _Note(
          'Add dated events to show dots on the calendar and agenda at 4x4.',
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < events.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: _ContentField(
                    key: ValueKey('cal-day-$i'),
                    label: 'Day',
                    initial: '${events[i]['day'] ?? 1}',
                    number: true,
                    onChanged: (v) {
                      final day = (int.tryParse(v) ?? 1).clamp(1, 31);
                      set('events', [
                        for (var j = 0; j < events.length; j++)
                          j == i ? {...events[j], 'day': day} : events[j],
                      ]);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContentField(
                    key: ValueKey('cal-title-$i'),
                    label: 'Event',
                    initial: '${events[i]['title'] ?? ''}',
                    onChanged: (v) => set('events', [
                      for (var j = 0; j < events.length; j++)
                        j == i ? {...events[j], 'title': v} : events[j],
                    ]),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove event',
                  onPressed: () => set('events', [
                    for (var j = 0; j < events.length; j++)
                      if (j != i) events[j],
                  ]),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add event'),
          onPressed: () => set('events', [
            ...events,
            {'day': DateTime.now().day, 'title': ''},
          ]),
        ),
      ],
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: onChanged,
      );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    String suffix = '',
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label  ${value.round()}$suffix'),
      Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    ],
  );

  /// Read-only live device values with a refresh button. These are
  /// never typed in: Android reads them from the device; on the web
  /// only battery may be available and the rest show as unavailable.
  Widget _deviceSection({bool batteryOnly = false}) {
    final async = ref.watch(deviceInfoProvider);
    final info = async.value ?? DeviceInfo.unavailable;
    final scheme = Theme.of(context).colorScheme;
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.smartphone, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'From your device',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh device info',
                onPressed: () => ref.invalidate(deviceInfoProvider),
              ),
            ],
          ),
          if (async.isLoading && async.value == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            )
          else ...[
            row(
              'Battery',
              info.hasBattery
                  ? '${info.batteryLabel}'
                        '${info.isCharging == true ? ' · Charging' : ''}'
                  : 'Unavailable here',
            ),
            if (!batteryOnly) ...[
              row(
                'Storage free',
                info.hasStorage
                    ? '${info.storageFreeLabel} of '
                          '${formatGigabytes(info.storageTotalBytes!)}'
                    : 'Unavailable here',
              ),
              row('Device', info.deviceLabel),
              row('Android version', info.androidLabel),
              row('Chip', info.chipLabel),
            ],
            if (info.source != DeviceInfoSource.android)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: _Note(
                  'Device info shows in full in the Android app. '
                  'The web preview can only read battery where the '
                  'browser allows it.',
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _tasksEditor() {
    final items = cMaps(c, 'items');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Note('Write your to-dos. Tick them off on the preview or here.'),
        const SizedBox(height: 8),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Checkbox(
                  value: items[i]['done'] == true,
                  onChanged: (v) => set('items', [
                    for (var j = 0; j < items.length; j++)
                      j == i ? {...items[j], 'done': v ?? false} : items[j],
                  ]),
                ),
                Expanded(
                  child: _ContentField(
                    key: ValueKey('task-$i'),
                    label: 'Task ${i + 1}',
                    initial: '${items[i]['text'] ?? ''}',
                    onChanged: (v) => set('items', [
                      for (var j = 0; j < items.length; j++)
                        j == i ? {...items[j], 'text': v} : items[j],
                    ]),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove task',
                  onPressed: () => set('items', [
                    for (var j = 0; j < items.length; j++)
                      if (j != i) items[j],
                  ]),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add task'),
          onPressed: () => set('items', [
            ...items,
            {'text': '', 'done': false},
          ]),
        ),
      ],
    );
  }

  Widget _countdownEditor() {
    final target = DateTime.tryParse(cStr(c, 'target')) ?? DateTime.now();
    final start = DateTime.tryParse(cStr(c, 'start')) ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(
          'What are you counting down to?',
          cStr(c, 'title'),
          (v) => set('title', v),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Target: ${target.day}/${target.month}/${target.year}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.calendar_month),
              label: const Text('Target date'),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: target,
                  firstDate: DateTime.now().subtract(
                    const Duration(days: 3650),
                  ),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                );
                if (picked != null) {
                  set('target', picked.toIso8601String());
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Start: ${start.day}/${start.month}/${start.year}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Start date'),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: start,
                  firstDate: DateTime.now().subtract(
                    const Duration(days: 3650),
                  ),
                  lastDate: target,
                );
                if (picked != null) {
                  set('start', picked.toIso8601String());
                }
              },
            ),
          ],
        ),
        _switch(
          'Repeat yearly (birthdays & anniversaries)',
          cBool(c, 'repeatYearly'),
          (v) => set('repeatYearly', v),
        ),
      ],
    );
  }

  Widget _citiesEditor() {
    final selected = cStrings(c, 'cities');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Note(
          'Pick up to 6 cities (standard-time offsets). Times update live.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final city in kWorldCities.keys)
              FilterChip(
                label: Text(city),
                selected: selected.contains(city),
                onSelected: (on) {
                  final next = on
                      ? [...selected, city].take(6).toList()
                      : selected.where((e) => e != city).toList();
                  if (next.isNotEmpty) set('cities', next);
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _contactsEditor() {
    final contacts = cMaps(c, 'contacts');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Note('Tap a contact on the preview to see their number.'),
        const SizedBox(height: 8),
        for (var i = 0; i < contacts.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: _ContentField(
                    key: ValueKey('contact-name-$i'),
                    label: 'Name',
                    initial: '${contacts[i]['name'] ?? ''}',
                    onChanged: (v) => set('contacts', [
                      for (var j = 0; j < contacts.length; j++)
                        j == i ? {...contacts[j], 'name': v} : contacts[j],
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContentField(
                    key: ValueKey('contact-phone-$i'),
                    label: 'Phone',
                    initial: '${contacts[i]['phone'] ?? ''}',
                    validator: _phoneValidator,
                    onChanged: (v) => set('contacts', [
                      for (var j = 0; j < contacts.length; j++)
                        j == i ? {...contacts[j], 'phone': v} : contacts[j],
                    ]),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove contact',
                  onPressed: () => set('contacts', [
                    for (var j = 0; j < contacts.length; j++)
                      if (j != i) contacts[j],
                  ]),
                ),
              ],
            ),
          ),
        if (contacts.length < 4)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: const Text('Pick from phone'),
                onPressed: () async {
                  final picked = await DeviceDataBridge.pickContact();
                  if (!context.mounted) return;
                  if (picked != null) {
                    set('contacts', [
                      ...contacts,
                      {'name': picked.name, 'phone': picked.phone},
                    ]);
                  } else {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Contact picker is available on Android.',
                          ),
                        ),
                      );
                  }
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add manually'),
                onPressed: () => set('contacts', [
                  ...contacts,
                  {'name': '', 'phone': ''},
                ]),
              ),
            ],
          ),
      ],
    );
  }

  Widget _shortcutsEditor() {
    final apps = cStrings(c, 'apps');
    final icons = cStrings(c, 'icons');
    final iconKeys = kShortcutIconMap.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < apps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Choose icon',
                  initialValue: i < icons.length
                      ? icons[i]
                      : iconKeys[i % iconKeys.length],
                  onSelected: (key) {
                    final next = [
                      for (var j = 0; j < apps.length; j++)
                        j == i
                            ? key
                            : (j < icons.length
                                  ? icons[j]
                                  : iconKeys[j % iconKeys.length]),
                    ];
                    set('icons', next);
                  },
                  itemBuilder: (_) => [
                    for (final entry in kShortcutIconMap.entries)
                      PopupMenuItem(
                        value: entry.key,
                        child: Row(
                          children: [
                            Icon(entry.value, size: 20),
                            const SizedBox(width: 8),
                            Text(entry.key),
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      kShortcutIconMap[i < icons.length ? icons[i] : ''] ??
                          kShortcutIconMap.values.elementAt(
                            i % kShortcutIconMap.length,
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContentField(
                    key: ValueKey('app-$i'),
                    label: 'App ${i + 1} label',
                    initial: apps[i],
                    onChanged: (v) => set('apps', [
                      for (var j = 0; j < apps.length; j++)
                        j == i ? v : apps[j],
                    ]),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove shortcut',
                  onPressed: () {
                    final packages = cStrings(c, 'packages');
                    widget.onChanged({
                      'apps': [
                        for (var j = 0; j < apps.length; j++)
                          if (j != i) apps[j],
                      ],
                      if (packages.isNotEmpty)
                        'packages': [
                          for (var j = 0; j < packages.length; j++)
                            if (j != i) packages[j],
                        ],
                    });
                  },
                ),
              ],
            ),
          ),
        if (apps.length < 4)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.apps, size: 18),
                label: const Text('Pick installed app'),
                onPressed: () async {
                  final installed = await DeviceDataBridge.getInstalledApps();
                  if (!context.mounted) return;
                  if (installed.isEmpty) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Installed app picker is available in the Android app.',
                          ),
                        ),
                      );
                    return;
                  }
                  final chosen = await showDialog<InstalledApp>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Pick an installed app'),
                      content: SizedBox(
                        width: double.maxFinite,
                        height: 360,
                        child: ListView.builder(
                          itemCount: installed.length,
                          itemBuilder: (_, idx) {
                            final app = installed[idx];
                            return ListTile(
                              title: Text(app.label),
                              subtitle: Text(app.packageName),
                              onTap: () => Navigator.pop(dCtx, app),
                            );
                          },
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  );
                  if (chosen == null) return;
                  final packages = cStrings(c, 'packages');
                  final nextPackages = [
                    for (var j = 0; j < apps.length; j++)
                      j < packages.length ? packages[j] : '',
                    chosen.packageName,
                  ];
                  widget.onChanged({
                    'apps': [...apps, chosen.label],
                    'packages': nextPackages,
                  });
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add custom'),
                onPressed: () => set('apps', [...apps, 'App']),
              ),
            ],
          ),
      ],
    );
  }

  Widget _expensesEditor() {
    final expenses = cMaps(c, 'expenses');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _text(
                'Currency symbol',
                cStr(c, 'currency', '₦'),
                (v) => set('currency', v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _text(
                'Weekly budget (0 = off)',
                '${cNum(c, 'weeklyBudget', 0).round()}',
                (v) => set('weeklyBudget', double.tryParse(v) ?? 0),
                number: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _expenseLabel,
                decoration: const InputDecoration(
                  labelText: 'Expense',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _expenseAmount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            IconButton.filled(
              icon: const Icon(Icons.add),
              tooltip: 'Add expense',
              onPressed: () {
                final value = double.tryParse(_expenseAmount.text.trim());
                if (value == null || value <= 0) return;
                set('expenses', [
                  ...expenses,
                  {
                    'label': _expenseLabel.text.trim().isEmpty
                        ? 'Expense'
                        : _expenseLabel.text.trim(),
                    'amount': value,
                    'date': DateTime.now().toIso8601String(),
                  },
                ]);
                _expenseLabel.clear();
                _expenseAmount.clear();
              },
            ),
          ],
        ),
        for (var i = expenses.length - 1; i >= 0; i--)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${expenses[i]['label'] ?? 'Expense'}'),
            subtitle: Text('${expenses[i]['date'] ?? ''}'.split('T').first),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatMoney(
                    (expenses[i]['amount'] as num?)?.toDouble() ?? 0,
                    cStr(c, 'currency', '₦'),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove expense',
                  onPressed: () => set('expenses', [
                    for (var j = 0; j < expenses.length; j++)
                      if (j != i) expenses[j],
                  ]),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _slideshowEditor() {
    final urls = cStrings(c, 'urls');
    final captions = cStrings(c, 'captions');
    List<String> withCaption(int i, String v) => [
      for (var j = 0; j < urls.length; j++)
        j == i ? v : (j < captions.length ? captions[j] : ''),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choices(
          'Crop shape',
          {for (final s in PhotoShape.values) s.name: s.label},
          cStr(c, 'shape', 'rounded'),
          (v) => set('shape', v),
        ),
        const SizedBox(height: 12),
        _slider(
          'Slide interval',
          cNum(c, 'interval', 4),
          2,
          30,
          (v) => set('interval', v.round()),
          suffix: 's',
        ),
        const _Note(
          'Paste image URLs. Tap the face for the next photo. '
          'Empty slots show a gradient.',
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < urls.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _ContentField(
                    key: ValueKey('slide-url-$i'),
                    label: 'Image URL ${i + 1}',
                    initial: urls[i],
                    validator: _urlValidator,
                    onChanged: (v) => set('urls', [
                      for (var j = 0; j < urls.length; j++)
                        j == i ? v : urls[j],
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _ContentField(
                    key: ValueKey('slide-cap-$i'),
                    label: 'Caption',
                    initial: i < captions.length ? captions[i] : '',
                    onChanged: (v) => set('captions', withCaption(i, v)),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove photo',
                  onPressed: () {
                    set('urls', [
                      for (var j = 0; j < urls.length; j++)
                        if (j != i) urls[j],
                    ]);
                  },
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add photo'),
          onPressed: () {
            set('urls', [...urls, '']);
            set('captions', [...captions, '']);
          },
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}

/// Text field that keeps its own controller so typing is never
/// fought by rebuilds, while still following external changes.
class _ContentField extends StatefulWidget {
  const _ContentField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.number = false,
    this.maxLines = 1,
    this.validator,
  });
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final bool number;
  final int maxLines;

  /// Inline validation. Invalid input shows an error and is NOT
  /// propagated, so a typo never overwrites the saved value.
  final String? Function(String)? validator;

  @override
  State<_ContentField> createState() => _ContentFieldState();
}

class _ContentFieldState extends State<_ContentField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  final _focus = FocusNode();
  String? _error;

  String? _validate(String v) {
    if (widget.validator != null) return widget.validator!(v);
    if (widget.number &&
        v.trim().isNotEmpty &&
        double.tryParse(v.trim()) == null) {
      return 'Enter a number';
    }
    return null;
  }

  @override
  void didUpdateWidget(_ContentField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _controller.text != widget.initial) {
      _controller.text = widget.initial;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    focusNode: _focus,
    maxLines: widget.maxLines,
    keyboardType: widget.number
        ? const TextInputType.numberWithOptions(decimal: true, signed: true)
        : TextInputType.text,
    decoration: InputDecoration(
      labelText: widget.label,
      border: const OutlineInputBorder(),
      isDense: true,
      errorText: _error,
    ),
    onChanged: (v) {
      final error = _validate(v);
      setState(() => _error = error);
      if (error == null) widget.onChanged(v);
    },
  );
}
