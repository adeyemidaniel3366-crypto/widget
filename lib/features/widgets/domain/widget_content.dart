import 'dart:math' as math;

/// Typed accessors + defaults + pure logic for the user-entered
/// content stored in [WidgetConfig.content]. Everything here is
/// JSON-shaped so it persists exactly as the editor saved it.

typedef ContentMap = Map<String, Object?>;

String cStr(ContentMap c, String key, [String fallback = '']) =>
    c[key] is String ? c[key] as String : fallback;

double cNum(ContentMap c, String key, [double fallback = 0]) =>
    c[key] is num && (c[key] as num).isFinite
    ? (c[key] as num).toDouble()
    : fallback;

bool cBool(ContentMap c, String key, [bool fallback = false]) =>
    c[key] is bool ? c[key] as bool : fallback;

List<Object?> cList(ContentMap c, String key) =>
    c[key] is List ? List<Object?>.from(c[key] as List) : const [];

List<String> cStrings(ContentMap c, String key) => [
  for (final v in cList(c, key))
    if (v is String) v,
];

List<ContentMap> cMaps(ContentMap c, String key) => [
  for (final v in cList(c, key))
    if (v is Map) v.cast<String, Object?>(),
];

/// Starting content for a widget the user has not customised yet.
/// These are editable starting values, shown as-is until changed.
ContentMap defaultContent(String widgetId, {DateTime? now}) {
  final today = now ?? DateTime.now();
  return switch (widgetId) {
    'stacked_clock' => {'hour24': true, 'showSeconds': true},
    'today_glance' => {
      'event': 'Design review',
      'eventTime': '16:30',
      'temp': '27',
    },
    'month_calendar' => {'event': 'Payday · Friday'},
    'weather_now' => {
      'city': 'Lagos',
      'temp': '27',
      'condition': 'Partly cloudy',
      'high': '30',
      'low': '24',
    },
    // Battery level/charging come from the device, not content;
    // only display options are stored. Old saves with level /
    // charging / minutes keys are ignored.
    'battery_ring' => {'showRemaining': true, 'showCharging': true},
    'tasks' => {
      'items': [
        {'text': 'Reply to Ada', 'done': true},
        {'text': 'Pick up parcel', 'done': false},
        {'text': 'Sketch the clock face', 'done': false},
      ],
    },
    'pinned_note' => {
      'title': 'NOTE',
      'body': 'Buy plant milk\nand a new notebook.',
    },
    'daily_quote' => {'quote': '', 'author': '', 'index': 0},
    'photo_frame' => {'url': '', 'caption': 'Lagos dusk'},
    'countdown' => {
      'title': 'Trip to Accra',
      'target': today.add(const Duration(days: 36)).toIso8601String(),
    },
    // Only toggle states are stored. Storage, battery, device
    // model, Android version and chip are read from the device
    // (see core/device); old saves carrying those keys are ignored.
    'quick_toggles' => {
      'wifi': false,
      'data': true,
      'bluetooth': false,
      'location': true,
    },
    'habit_streak' => {
      'name': 'Read 10 pages',
      'goal': 5,
      'checkins': <String>[],
    },
    'world_clock' => {
      'cities': ['Lagos', 'London', 'Tokyo'],
    },
    'pomodoro' => {
      'minutes': 25,
      'remaining': 25 * 60,
      'running': false,
      'endsAt': 0,
    },
    'now_playing' => {
      'tracks': [
        'Golden Hour|Kofi & The Tide',
        'Night Drive|Amara',
        'Slow Sunday|The Tide',
      ],
      'index': 0,
      'playing': false,
      'progress': 0,
      'startedAt': 0,
    },
    'favourite_contacts' => {
      'contacts': [
        {'name': 'Ada', 'phone': ''},
        {'name': 'Kofi', 'phone': ''},
        {'name': 'Amara', 'phone': ''},
        {'name': 'Chi', 'phone': ''},
      ],
    },
    'app_shortcuts' => {
      'apps': ['Phone', 'Maps', 'Camera', 'Notes'],
    },
    'expense_snapshot' => {'expenses': <Object?>[], 'currency': '₦'},
    'steps_activity' => {'steps': 7248, 'goal': 8000},
    'sun_moon' => {'sunrise': '06:24', 'sunset': '18:41'},
    'search_bar' => {'hint': 'Search apps, widgets, web'},
    'photo_slideshow' => {
      'urls': ['', ''],
      'captions': ['Harbour', 'Dusk'],
      'index': 0,
    },
    _ => const {},
  };
}

/// Saved content merged over defaults, so old saves missing new keys
/// still render, and user values always win.
ContentMap contentFor(String widgetId, ContentMap saved) => {
  ...defaultContent(widgetId),
  ...saved,
};

const List<(String, String)> kBundledQuotes = [
  ('Small steps, every day.', 'Daily quote'),
  ('Done is better than perfect.', 'Sheryl Sandberg'),
  ('The best time to start was yesterday. The next best is now.', 'Proverb'),
  ('Focus is a matter of deciding what not to do.', 'John Carmack'),
  ('How we spend our days is how we spend our lives.', 'Annie Dillard'),
  ('Simplicity is the hardest feature to ship.', 'Daily quote'),
  ('Make it work, make it right, make it fast.', 'Kent Beck'),
];

/// Cities offered for World Clock: name → UTC offset hours.
/// (Standard-time offsets; DST is not modelled.)
const Map<String, double> kWorldCities = {
  'Lagos': 1,
  'Accra': 0,
  'London': 0,
  'Paris': 1,
  'Cairo': 2,
  'Johannesburg': 2,
  'Dubai': 4,
  'Mumbai': 5.5,
  'Singapore': 8,
  'Tokyo': 9,
  'Sydney': 10,
  'New York': -5,
  'Chicago': -6,
  'Denver': -7,
  'Los Angeles': -8,
  'São Paulo': -3,
};

DateTime cityTime(String city, DateTime nowUtc) {
  final offset = kWorldCities[city] ?? 0;
  return nowUtc.add(Duration(minutes: (offset * 60).round()));
}

/// Remaining time to [target] from [now], never negative.
({int days, int hours, int minutes, bool passed}) countdownRemaining(
  DateTime target,
  DateTime now,
) {
  final diff = target.difference(now);
  if (diff.isNegative) {
    return (days: 0, hours: 0, minutes: 0, passed: true);
  }
  return (
    days: diff.inDays,
    hours: diff.inHours % 24,
    minutes: diff.inMinutes % 60,
    passed: false,
  );
}

/// Today / this-week (Mon–Sun) totals from expense entries
/// ({label, amount, date: ISO string}).
({double today, double week, List<double> last7}) expenseTotals(
  List<ContentMap> expenses,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  var todayTotal = 0.0;
  var weekTotal = 0.0;
  final last7 = List<double>.filled(7, 0);
  for (final e in expenses) {
    final rawAmount = e['amount'];
    final amount = rawAmount is num && rawAmount.isFinite
        ? rawAmount.toDouble()
        : 0.0;
    final rawDate = e['date'];
    final date = rawDate is String ? DateTime.tryParse(rawDate) : null;
    if (date == null) continue;
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) todayTotal += amount;
    if (!day.isBefore(monday) &&
        day.isBefore(monday.add(const Duration(days: 7)))) {
      weekTotal += amount;
    }
    final ago = today.difference(day).inDays;
    if (ago >= 0 && ago < 7) last7[6 - ago] += amount;
  }
  return (today: todayTotal, week: weekTotal, last7: last7);
}

String _dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Consecutive-day streak ending today (or yesterday, so an
/// unchecked today does not break it yet) + this week's Mon–Sun flags.
({int streak, List<bool> week, bool checkedToday}) habitStats(
  List<String> checkins,
  DateTime now,
) {
  final days = checkins.toSet();
  final today = DateTime(now.year, now.month, now.day);
  final checkedToday = days.contains(_dayKey(today));
  var cursor = checkedToday ? today : today.subtract(const Duration(days: 1));
  var streak = 0;
  while (days.contains(_dayKey(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final week = [
    for (var i = 0; i < 7; i++)
      days.contains(_dayKey(monday.add(Duration(days: i)))),
  ];
  return (streak: streak, week: week, checkedToday: checkedToday);
}

String todayKey(DateTime now) => _dayKey(now);

/// Moon phase from the date: fraction through the synodic month
/// (0 = new, 0.5 = full), illumination, and a friendly name.
/// Reference new moon: 2000-01-06 18:14 UTC.
({double fraction, double illumination, String name}) moonPhase(DateTime now) {
  final ref = DateTime.utc(2000, 1, 6, 18, 14);
  final days = now.toUtc().difference(ref).inMinutes / (60 * 24);
  const synodic = 29.53058867;
  var fraction = (days % synodic) / synodic;
  if (fraction < 0) fraction += 1;
  final illumination = (1 - math.cos(2 * math.pi * fraction)) / 2;
  final name = switch (fraction) {
    < 0.03 || > 0.97 => 'New moon',
    < 0.22 => 'Waxing crescent',
    < 0.28 => 'First quarter',
    < 0.47 => 'Waxing gibbous',
    < 0.53 => 'Full moon',
    < 0.72 => 'Waning gibbous',
    < 0.78 => 'Last quarter',
    _ => 'Waning crescent',
  };
  return (fraction: fraction, illumination: illumination, name: name);
}

/// Parse `#RRGGBB`, `RRGGBB`, `#AARRGGBB` or `AARRGGBB` into ARGB.
/// Returns null when the text is not a valid hex colour.
int? parseHexColor(String text) {
  var hex = text.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (!RegExp(r'^[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(hex) &&
      !RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(hex)) {
    return null;
  }
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  return int.tryParse(hex, radix: 16);
}

String hexColor(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

String formatMoney(double amount, String currency) {
  final whole = amount.round();
  final digits = whole.abs().toString();
  final buf = StringBuffer(whole < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '$currency$buf';
}

String two(int v) => v.toString().padLeft(2, '0');

/// True for an http(s) URL with a host — the only shape photo faces
/// will load. Empty is allowed by callers that treat it as "unset".
bool isValidImageUrl(String text) {
  final uri = Uri.tryParse(text.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

/// Loose phone check: digits with optional +, spaces, dashes, parens.
bool isValidPhone(String text) {
  final t = text.trim();
  if (t.isEmpty) return true; // optional field
  return RegExp(r'^[+]?[0-9][0-9 \-()]{5,}$').hasMatch(t);
}
