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
    'stacked_clock' => {'hour24': true, 'showSeconds': true, 'showWeek': false},
    // Event and temperature come from the phone's calendar and location.
    'today_glance' => {'unit': 'C'},
    // Events come from the phone's calendar.
    'month_calendar' => const {},
    // An empty place means "where this phone is".
    'weather_now' => {'place': '', 'unit': 'C'},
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
      'paper': 'cream',
      'textSize': 'medium',
    },
    'daily_quote' => {'quote': '', 'author': '', 'index': 0, 'style': 'serif'},
    'photo_frame' => {'url': '', 'caption': '', 'shape': 'rounded'},
    'countdown' => {
      'title': 'Trip to Accra',
      'target': today.add(const Duration(days: 36)).toIso8601String(),
      'start': today.toIso8601String(),
      'repeatYearly': false,
    },
    // Everything on this dashboard is read from the device
    // (see core/device); older saved values are ignored.
    'quick_toggles' => const {},
    'habit_streak' => {
      'name': 'Read 10 pages',
      'goal': 5,
      'checkins': <String>[],
    },
    'world_clock' => {
      'cities': ['Lagos', 'London', 'Tokyo'],
      'hour24': true,
    },
    'pomodoro' => {
      'minutes': 25,
      'remaining': 25 * 60,
      'running': false,
      'endsAt': 0,
      'sessions': 0,
    },
    // The track comes from whatever app is playing on the phone.
    'now_playing' => const {},
    'favourite_contacts' => {'contacts': <Object?>[]},
    // Empty shows the phone's own dialler, messages, browser, camera.
    'app_shortcuts' => {'apps': <String>[], 'packages': <String>[]},
    'expense_snapshot' => {
      'expenses': <Object?>[],
      'currency': '₦',
      'weeklyBudget': 0,
    },
    'steps_activity' => {'goal': 8000},
    // An empty place means "where this phone is".
    'sun_moon' => {'place': ''},
    'search_bar' => {'hint': ''},
    'photo_slideshow' => {
      'urls': <String>[],
      'captions': <String>[],
      'index': 0,
      'interval': 4,
      'shape': 'rounded',
    },
    // [count] is for [day]; any other day starts at zero.
    'water_tracker' => {'goal': 8, 'day': '', 'count': 0},
    // Worked out from the date, and read from the phone's calendar.
    'year_progress' || 'agenda' => const {},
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

/// Time zone names for [kWorldCities], so Android can supply today's
/// offset with daylight saving applied.
const Map<String, String> kCityZones = {
  'Lagos': 'Africa/Lagos',
  'Accra': 'Africa/Accra',
  'London': 'Europe/London',
  'Paris': 'Europe/Paris',
  'Cairo': 'Africa/Cairo',
  'Johannesburg': 'Africa/Johannesburg',
  'Dubai': 'Asia/Dubai',
  'Mumbai': 'Asia/Kolkata',
  'Singapore': 'Asia/Singapore',
  'Tokyo': 'Asia/Tokyo',
  'Sydney': 'Australia/Sydney',
  'New York': 'America/New_York',
  'Chicago': 'America/Chicago',
  'Denver': 'America/Denver',
  'Los Angeles': 'America/Los_Angeles',
  'São Paulo': 'America/Sao_Paulo',
};

/// Offset in minutes: the phone's time zone data when [zoneOffsets] has
/// it, otherwise the fixed standard-time offset.
int cityOffsetMinutes(String city, [Map<String, int> zoneOffsets = const {}]) =>
    zoneOffsets[kCityZones[city]] ?? ((kWorldCities[city] ?? 0) * 60).round();

DateTime cityTime(
  String city,
  DateTime nowUtc, [
  Map<String, int> zoneOffsets = const {},
]) => nowUtc.add(Duration(minutes: cityOffsetMinutes(city, zoneOffsets)));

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

/// Glasses of water counted today.
int waterToday(ContentMap c, DateTime now) =>
    cStr(c, 'day') == todayKey(now) ? cNum(c, 'count').round() : 0;

/// How much of the year, month and week has passed, 0 to 1.
({double year, double month, double week, int daysLeft}) yearProgress(
  DateTime now,
) {
  // Whole days in UTC, so a daylight-saving change counts as a full one.
  final start = DateTime.utc(now.year);
  final days = DateTime.utc(now.year + 1).difference(start).inDays;
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(start).inDays;
  final ofDay = (now.hour * 60 + now.minute) / Duration.minutesPerDay;
  return (
    year: (day + ofDay) / days,
    month: (now.day - 1 + ofDay) / DateTime.utc(now.year, now.month + 1, 0).day,
    week: (now.weekday - 1 + ofDay) / 7,
    daysLeft: days - day - 1,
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

/// Date-seeded daily quote index, offset by manual refreshes.
(String quote, String author) dailyQuoteFor(ContentMap c, DateTime now) {
  final custom = cStr(c, 'quote').trim();
  if (custom.isNotEmpty) {
    return (custom, cStr(c, 'author', 'You'));
  }
  final daySeed = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(2020)).inDays;
  final offset = cNum(c, 'index').toInt();
  final idx =
      ((daySeed + offset) % kBundledQuotes.length + kBundledQuotes.length) %
      kBundledQuotes.length;
  return kBundledQuotes[idx];
}

/// Next occurrence of [target] when [repeatYearly] is enabled.
DateTime effectiveCountdownTarget(
  DateTime target,
  DateTime now, {
  bool repeatYearly = false,
}) {
  if (!repeatYearly || !target.isBefore(now)) return target;
  var next = DateTime(
    now.year,
    target.month,
    target.day,
    target.hour,
    target.minute,
  );
  if (next.isBefore(now)) {
    next = DateTime(
      now.year + 1,
      target.month,
      target.day,
      target.hour,
      target.minute,
    );
  }
  return next;
}

/// Real elapsed/total progress (0..1) when [start] is before [target].
double countdownProgress(DateTime? start, DateTime target, DateTime now) {
  if (!target.isAfter(now)) return 1.0;
  if (start != null && start.isBefore(target)) {
    final total = target.difference(start).inMinutes;
    if (total > 0) {
      final elapsed = now.difference(start).inMinutes.clamp(0, total);
      return (elapsed / total).clamp(0.04, 1.0);
    }
  }
  final days = target.difference(now).inDays;
  return (1 - (days / 60)).clamp(0.05, 1.0);
}

/// Format UTC offset for a world clock city, e.g. `UTC+1` or `UTC+5:30`.
String cityOffsetLabel(String city, [Map<String, int> zoneOffsets = const {}]) {
  final offset = cityOffsetMinutes(city, zoneOffsets);
  final sign = offset >= 0 ? '+' : '-';
  final hours = offset.abs() ~/ 60;
  final mins = offset.abs() % 60;
  return mins == 0 ? 'UTC$sign$hours' : 'UTC$sign$hours:${two(mins)}';
}

/// Human-friendly next solar event relative to [now].
String nextSolarEvent(String sunrise, String sunset, DateTime now) {
  DateTime? parseToday(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(now.year, now.month, now.day, h, m);
  }

  final rise =
      parseToday(sunrise) ?? DateTime(now.year, now.month, now.day, 6, 24);
  final set =
      parseToday(sunset) ?? DateTime(now.year, now.month, now.day, 18, 41);
  if (now.isBefore(rise)) {
    final d = rise.difference(now);
    return 'Sunrise in ${d.inHours}h ${d.inMinutes % 60}m';
  }
  if (now.isBefore(set)) {
    final d = set.difference(now);
    return 'Sunset in ${d.inHours}h ${d.inMinutes % 60}m';
  }
  final tomorrowRise = rise.add(const Duration(days: 1));
  final d = tomorrowRise.difference(now);
  return 'Sunrise in ${d.inHours}h ${d.inMinutes % 60}m';
}

/// WCAG relative contrast ratio between two colours (1..21).
double contrastRatio(int argbA, int argbB) {
  double lum(int argb) {
    double ch(int c) {
      final s = c / 255.0;
      return s <= 0.03928
          ? s / 12.92
          : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    final r = ch((argb >> 16) & 0xFF);
    final g = ch((argb >> 8) & 0xFF);
    final b = ch(argb & 0xFF);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  final l1 = lum(argbA);
  final l2 = lum(argbB);
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

/// City presets (lat, lon, standard UTC offset hours) for solar sunrise/sunset.
const Map<String, ({double lat, double lon, double tz})> kSolarCities = {
  'Lagos': (lat: 6.52, lon: 3.38, tz: 1),
  'London': (lat: 51.51, lon: -0.13, tz: 0),
  'New York': (lat: 40.71, lon: -74.01, tz: -5),
  'Tokyo': (lat: 35.68, lon: 139.77, tz: 9),
  'Nairobi': (lat: -1.29, lon: 36.82, tz: 3),
  'Sydney': (lat: -33.87, lon: 151.21, tz: 10),
};

/// Pure-Dart NOAA solar approximation returning `"HH:MM"` local sunrise/sunset.
({String sunrise, String sunset}) calculateSolarTimes(
  DateTime date,
  double latDeg,
  double lonDeg,
  double tzHours,
) {
  final startOfYear = DateTime.utc(date.year);
  final dayOfYear =
      DateTime.utc(
        date.year,
        date.month,
        date.day,
      ).difference(startOfYear).inDays +
      1;
  final gamma = 2 * math.pi / 365 * (dayOfYear - 1);
  final eqTime =
      229.18 *
      (0.000075 +
          0.001868 * math.cos(gamma) -
          0.032077 * math.sin(gamma) -
          0.014615 * math.cos(2 * gamma) -
          0.040849 * math.sin(2 * gamma));
  final decl =
      0.006918 -
      0.399912 * math.cos(gamma) +
      0.070257 * math.sin(gamma) -
      0.006758 * math.cos(2 * gamma) +
      0.000907 * math.sin(2 * gamma) -
      0.002697 * math.cos(3 * gamma) +
      0.00148 * math.sin(3 * gamma);
  final latRad = latDeg * math.pi / 180;
  final zenithRad = 90.833 * math.pi / 180;
  final cosHa =
      (math.cos(zenithRad) / (math.cos(latRad) * math.cos(decl))) -
      math.tan(latRad) * math.tan(decl);
  if (cosHa.abs() > 1) {
    return (sunrise: '06:00', sunset: '18:00');
  }
  final haDeg = math.acos(cosHa) * 180 / math.pi;
  final solarNoonMin = 720 - 4 * lonDeg - eqTime + tzHours * 60;
  String fmt(double mins) {
    final m = ((mins.round() % 1440) + 1440) % 1440;
    return '${two(m ~/ 60)}:${two(m % 60)}';
  }

  return (
    sunrise: fmt(solarNoonMin - 4 * haDeg),
    sunset: fmt(solarNoonMin + 4 * haDeg),
  );
}
