import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../../../core/platform/device_data.dart';

import '../domain/widget_content.dart';
import 'device_pickers.dart';
import 'device_sources.dart';
import 'faces/action_faces.dart'
    show kGoogleApp, kSearchEngines, savedShortcuts, slideshowPhotos;
import 'faces/face_shared.dart' show photoImage;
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
        _connection(
          DeviceAccess.calendar,
          on: 'Next event comes from your calendar',
          off: 'Connect your calendar to show the next event',
        ),
        _connection(
          DeviceAccess.location,
          on: 'Weather is for where you are',
          off: 'Turn on location to show the temperature',
        ),
        _unitChoice(),
      ],
      'month_calendar' => [
        _connection(
          DeviceAccess.calendar,
          on: 'Events come from your calendar',
          off: 'Connect your calendar to show your events',
        ),
        const _Note(
          'Days with an event get a dot. The 4x4 size also lists what is '
          'coming up. Your calendar is only read on this phone.',
        ),
      ],
      'weather_now' => [
        _placeEditor(
          onText: 'Showing the weather where you are',
          offText: 'Turn on location to show your weather',
        ),
        _unitChoice(),
        const _Note(
          'Forecast by Open-Meteo, which receives your approximate location '
          'or the city you enter. Updates about every 30 minutes.',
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
        _photoEditor(),
        _text('Caption', cStr(c, 'caption'), (v) => set('caption', v)),
      ],
      'countdown' => [_countdownEditor()],
      'quick_toggles' => [
        const _Note(
          'The torch switches on right from the widget. Android only lets its '
          'own settings change the rest, so those open the right settings page.',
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
          'In the Android app, times follow your phone’s time zone data, '
          'daylight saving included. The web preview uses standard time.',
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
        _connection(
          DeviceAccess.media,
          on: 'Showing what plays on this phone',
          off: 'Connect to show and control your music',
        ),
        const _Note(
          'Works with any music, podcast or video app. Android calls this '
          'permission notification access; Material 0 only reads the current '
          'track and its cover, and nothing leaves your phone.',
        ),
      ],
      'favourite_contacts' => [_contactsEditor()],
      'app_shortcuts' => [_shortcutsEditor()],
      'expense_snapshot' => [_expensesEditor()],
      'steps_activity' => [
        _connection(
          DeviceAccess.activity,
          on: 'Counting steps with this phone',
          off: 'Connect your phone’s step counter',
        ),
        _text(
          'Daily goal',
          '${cNum(c, 'goal', 8000).round()}',
          (v) => set('goal', int.tryParse(v) ?? cNum(c, 'goal', 8000).round()),
          number: true,
        ),
        const _Note(
          'Steps are counted from midnight, starting when you connect. They '
          'stay on this phone.',
        ),
      ],
      'sun_moon' => [
        _placeEditor(
          onText: 'Worked out for where you are',
          offText: 'Turn on location for your sunrise and sunset',
          presets: kSolarCities.keys,
        ),
        const _Note('Worked out on your phone from the date and place.'),
      ],
      'search_bar' => [
        if (DeviceDataBridge.isAndroid) ...[
          _browserChoice(cStr(c, 'browser')),
          const SizedBox(height: 16),
        ],
        if (cStr(c, 'browser') != kGoogleApp) ...[
          _choices(
            'Search with',
            kSearchEngines,
            kSearchEngines.containsKey(cStr(c, 'engine'))
                ? cStr(c, 'engine')
                : 'google',
            (v) => set('engine', v),
          ),
          const SizedBox(height: 8),
        ],
        _switch(
          'Voice search button',
          cBool(c, 'mic', true),
          (v) => set('mic', v),
        ),
        _text('Hint text (optional)', cStr(c, 'hint'), (v) => set('hint', v)),
        const _Note(
          'Tap the bar to type, or the microphone to speak. An address such '
          'as wikipedia.org opens straight away. In this app the bar also '
          'finds your apps.',
        ),
      ],
      'photo_slideshow' => [_slideshowEditor()],
      'water_tracker' => [
        _slider(
          'Glasses a day',
          cNum(c, 'goal', 8),
          1,
          20,
          (v) => set('goal', v.round()),
        ),
        const _Note(
          'Tap + on the widget for every glass. It starts again at '
          'zero each day.',
        ),
      ],
      'year_progress' => [
        const _Note('Worked out from today’s date. Nothing to fill in.'),
      ],
      'agenda' => [
        _connection(
          DeviceAccess.calendar,
          on: 'Events come from your calendar',
          off: 'Connect your calendar to show your events',
        ),
        const _Note('Your calendar is only read on this phone.'),
      ],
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

  Widget _unitChoice() => _choices(
    'Unit',
    const {'C': '°C', 'F': '°F'},
    cStr(c, 'unit', 'C'),
    (v) => set('unit', v),
  );

  /// One row per phone source: connected, or what to do about it.
  Widget _connection(
    DeviceAccess access, {
    required String on,
    required String off,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final connected =
        ref.watch(deviceAccessProvider).value?.contains(access) ?? false;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            connected ? Icons.check_circle_outline : Icons.smartphone,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              !DeviceDataBridge.isAndroid
                  ? 'Reads from your phone in the Android app'
                  : connected
                  ? on
                  : off,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (DeviceDataBridge.isAndroid && !connected) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => unawaited(connectDevice(context, ref, access)),
              child: const Text('Connect'),
            ),
          ] else
            const SizedBox(height: 40),
        ],
      ),
    );
  }

  /// Where a place-based widget looks: this phone, or a chosen city.
  Widget _placeEditor({
    required String onText,
    required String offText,
    Iterable<String>? presets,
  }) {
    final place = cStr(c, 'place');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _connection(DeviceAccess.location, on: onText, off: offText),
        const SizedBox(height: 14),
        if (presets != null)
          _choices(
            'Place',
            {'': 'Where I am', for (final p in presets) p: p},
            place,
            (v) => set('place', v),
          )
        else
          _PlaceField(
            key: ValueKey('place-$place'),
            initial: place,
            onSubmitted: (v) => set('place', v),
          ),
      ],
    );
  }

  Widget _photoEditor() {
    final url = cStr(c, 'url');
    final has = url.trim().isNotEmpty;
    return Row(
      children: [
        if (has) ...[
          _thumb(url, onRemove: () => set('url', '')),
          const SizedBox(width: 12),
        ],
        FilledButton.icon(
          icon: const Icon(Icons.photo_library_outlined, size: 18),
          label: Text(has ? 'Change photo' : 'Choose from gallery'),
          onPressed: () async {
            final paths = await choosePhotos(context);
            if (mounted && paths.isNotEmpty) set('url', paths.first);
          },
        ),
      ],
    );
  }

  Widget _thumb(String url, {required VoidCallback onRemove}) => SizedBox(
    width: 84,
    height: 84,
    child: Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: photoImage(url),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xCC101114),
              foregroundColor: Colors.white,
              minimumSize: const Size(32, 32),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Remove photo',
            onPressed: onRemove,
          ),
        ),
      ],
    ),
  );

  /// Where searches open: the default browser, another one, or the
  /// Google app.
  Widget _browserChoice(String chosen) {
    final browsers = ref.watch(browsersProvider).value ?? const <WebBrowser>[];
    final fallback = browsers.where((b) => b.isDefault).firstOrNull;
    final known = browsers.any((b) => b.packageName == chosen);
    return _choices(
      'Open in',
      {
        '': fallback == null
            ? 'Default browser'
            : '${fallback.label} (default)',
        for (final b in browsers)
          if (!b.isDefault) b.packageName: b.label,
      },
      known && chosen != fallback?.packageName ? chosen : '',
      (v) => set('browser', v),
    );
  }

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
                final minDate = DateTime.now().subtract(
                  const Duration(days: 3650),
                );
                final maxDate = DateTime.now().add(const Duration(days: 3650));
                final initial = target.isBefore(minDate)
                    ? minDate
                    : (target.isAfter(maxDate) ? maxDate : target);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: minDate,
                  lastDate: maxDate,
                );
                if (!mounted) return;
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
                final minDate = DateTime.now().subtract(
                  const Duration(days: 3650),
                );
                final lastDate = target.isBefore(minDate) ? minDate : target;
                final initial = start.isBefore(minDate)
                    ? minDate
                    : (start.isAfter(lastDate) ? lastDate : start);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: minDate,
                  lastDate: lastDate,
                );
                if (!mounted) return;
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
        const _Note('Pick up to 6 cities.'),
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
    final contacts = [
      for (final p in cMaps(c, 'contacts'))
        if ('${p['phone'] ?? ''}'.trim().isNotEmpty) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < contacts.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: Text('${contacts[i]['name'] ?? ''}'),
            subtitle: Text('${contacts[i]['phone'] ?? ''}'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove ${contacts[i]['name'] ?? 'contact'}',
              onPressed: () => set('contacts', [
                for (var j = 0; j < contacts.length; j++)
                  if (j != i) contacts[j],
              ]),
            ),
          ),
        if (contacts.length < kMaxTiles)
          FilledButton.icon(
            icon: const Icon(Icons.person_add_alt, size: 18),
            label: const Text('Choose from contacts'),
            onPressed: () async {
              final person = await chooseContact(context);
              if (!mounted || person == null) return;
              set('contacts', [
                ...contacts,
                {'name': person.name, 'phone': person.phone},
              ]);
            },
          ),
        const SizedBox(height: 10),
        const _Note(
          'Up to four people. You pick each one, so the app never reads the '
          'rest of your contacts.',
        ),
      ],
    );
  }

  Widget _shortcutsEditor() {
    final saved = savedShortcuts(c);
    void save(List<InstalledApp> apps) => widget.onChanged({
      'apps': [for (final a in apps) a.label],
      'packages': [for (final a in apps) a.packageName],
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final app in saved)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AppIconImage(app, size: 40),
            title: Text(app.label),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove ${app.label}',
              onPressed: () => save([
                for (final a in saved)
                  if (a.packageName != app.packageName) a,
              ]),
            ),
          ),
        FilledButton.icon(
          icon: const Icon(Icons.apps, size: 18),
          label: Text(saved.isEmpty ? 'Choose apps' : 'Change apps'),
          onPressed: () async {
            final apps = await chooseApps(context, saved);
            if (mounted && apps != null) save(apps);
          },
        ),
        const SizedBox(height: 10),
        const _Note(
          'Up to four apps from your phone. Until you choose, the widget '
          'shows your phone, messages, browser and camera apps.',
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
                if (value == null || !value.isFinite || value <= 0) return;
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
    final photos = slideshowPhotos(c);
    void save(List<({String url, String caption})> next) => widget.onChanged({
      'urls': [for (final p in next) p.url],
      'captions': [for (final p in next) p.caption],
      'index': 0,
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photos.isNotEmpty) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < photos.length; i++)
                _thumb(
                  photos[i].url,
                  onRemove: () => save([
                    for (var j = 0; j < photos.length; j++)
                      if (j != i) photos[j],
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (photos.length < kMaxSlides)
          FilledButton.icon(
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(
              photos.isEmpty ? 'Choose from gallery' : 'Add more photos',
            ),
            onPressed: () async {
              final paths = await choosePhotos(
                context,
                max: kMaxSlides - photos.length,
              );
              if (!mounted || paths.isEmpty) return;
              save([...photos, for (final p in paths) (url: p, caption: '')]);
            },
          ),
        const SizedBox(height: 16),
        _choices(
          'Crop shape',
          {for (final s in PhotoShape.values) s.name: s.label},
          cStr(c, 'shape', 'rounded'),
          (v) => set('shape', v),
        ),
        const _Note(
          'Up to $kMaxSlides photos. The widget changes photo every half hour; '
          'tap it for the next one.',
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

/// City to show instead of the phone's location. Applied on submit, so
/// half-typed names are never looked up.
class _PlaceField extends StatefulWidget {
  const _PlaceField({
    super.key,
    required this.initial,
    required this.onSubmitted,
  });
  final String initial;
  final ValueChanged<String> onSubmitted;

  @override
  State<_PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<_PlaceField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      labelText: 'Or show another city',
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: widget.initial.isEmpty
          ? IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Show this city',
              onPressed: () => widget.onSubmitted(_controller.text.trim()),
            )
          : IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Use my location',
              onPressed: () => widget.onSubmitted(''),
            ),
    ),
    onSubmitted: (v) => widget.onSubmitted(v.trim()),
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
    if (old.initial != widget.initial &&
        !_focus.hasFocus &&
        _controller.text != widget.initial) {
      _controller.text = widget.initial;
      _error = null;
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
