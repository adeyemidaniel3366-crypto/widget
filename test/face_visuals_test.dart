import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/weather/open_meteo_weather_service.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/device_sources.dart';
import 'package:widget/features/widgets/presentation/faces/action_faces.dart';
import 'package:widget/features/widgets/presentation/faces/face_shared.dart';
import 'package:widget/features/widgets/presentation/faces/note_faces.dart';
import 'package:widget/features/widgets/presentation/faces/time_faces.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

DetailedWeatherReading _weather({bool isDay = true}) => DetailedWeatherReading(
  temperatureC: -12,
  condition: 'Partly cloudy',
  fetchedAt: DateTime(2026, 12, 29, 9, 5),
  place: 'Llanfairpwllgwyngyll',
  highC: 31,
  lowC: -14,
  hourly: const ['Now|-12', '10:00|-11', '11:00|-10', '12:00|-9', '13:00|-8'],
  isDay: isDay,
);

Future<void> _show(
  WidgetTester tester,
  String id,
  String size, {
  ContentMap content = const {},
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        weatherProvider.overrideWith((ref, place) async => _weather()),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 340,
              child: WidgetPreview(
                design: kWidgetCatalog.firstWhere((d) => d.id == id),
                config: WidgetConfig(
                  widgetId: id,
                  size: size,
                  mode: AppearanceMode.white,
                  content: content,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('accent text is readable on white for any accent', () {
    for (final accent in const [
      Color(0xFFF0A202),
      Color(0xFFFFFF00),
      Color(0xFFFFFFFF),
      Color(0xFF1A73E8),
    ]) {
      final ink = accentInk(accent, const Color(0xFF1C1B19));
      expect(
        contrastRatio(ink.toARGB32(), 0xFFFFFFFF),
        greaterThanOrEqualTo(4.5),
      );
      // Dark cards keep the exact accent.
      expect(accentInk(accent, const Color(0xFFF4F1EA)), accent);
    }
  });

  test('a clear night has no sun', () {
    expect(weatherIcon('Clear sky'), Icons.wb_sunny);
    expect(weatherIcon('Clear sky', isDay: false), Icons.nights_stay);
    expect(weatherIcon('Rain', isDay: false), Icons.water_drop);
    expect(
      DetailedWeatherReading.fromJson(_weather(isDay: false).toJson())!.isDay,
      isFalse,
    );
  });

  test('cities say how far away they are', () {
    final now = DateTime(2026, 12, 29, 22, 30);
    expect(
      cityDifference(DateTime.utc(2026, 12, 29, 22, 30), now),
      'Same time',
    );
    expect(
      cityDifference(DateTime.utc(2026, 12, 29, 17, 30), now),
      '5h behind',
    );
    expect(cityDifference(DateTime.utc(2026, 12, 30, 4), now), '5h 30m ahead');
  });

  test('weeks are numbered the ISO way', () {
    expect(weekOfYear(DateTime(2026, 12, 30)), 53);
    expect(weekOfYear(DateTime(2027, 1, 3)), 53);
    expect(weekOfYear(DateTime(2027, 1, 4)), 1);
  });

  // The app shows a widget at the size Android will place it.
  test('the first size is the one Android places', () {
    for (final design in kWidgetCatalog) {
      final info = File(
        'android/app/src/main/res/xml/${design.id}_widget_info.xml',
      ).readAsStringSync();
      String cells(String side) =>
          RegExp('targetCell$side="(\\d)"').firstMatch(info)!.group(1)!;
      expect(
        design.sizes.first,
        '${cells('Width')}x${cells('Height')}',
        reason: design.id,
      );
      expect(WidgetConfig(widgetId: design.id).size, design.sizes.first);
    }
  });

  test('battery time reads as hours', () {
    expect(durationLabel(45), '45m');
    expect(durationLabel(120), '2h');
    expect(durationLabel(125), '2h 5m');
  });

  test('pomodoro alternates focus and breaks, longer after four', () {
    ContentMap c = {'minutes': 25, 'sessions': 0, 'running': true};
    c = {...c, ...pomodoroFinished(c)};
    expect(c['onBreak'], true);
    expect(c['remaining'], 5 * 60);
    expect(c['running'], false);
    c = {...c, ...pomodoroFinished(c)};
    expect(c['onBreak'], false);
    expect(c['remaining'], 25 * 60);
    expect(c['sessions'], 1);

    final fourth = pomodoroFinished({'minutes': 25, 'sessions': 3});
    expect(fourth['remaining'], 15 * 60);
  });

  testWidgets('restyled faces fit every size, long text and large text', (
    tester,
  ) async {
    const busy = <String, ContentMap>{
      'pinned_note': {
        'textSize': 'large',
        'body': 'A long note that goes on and on, and then some more',
      },
      'tasks': {},
      'now_playing': {},
      'app_shortcuts': {},
      'steps_activity': {},
      'water_tracker': {},
      'year_progress': {},
      'agenda': {},
      'daily_quote': {'index': 2},
      'search_bar': {},
      'photo_frame': {},
      'weather_now': {},
      'today_glance': {},
      'stacked_clock': {'hour24': false, 'showWeek': true},
      'month_calendar': {},
      'countdown': {'title': 'A very long anniversary title that keeps going'},
      'world_clock': {
        'hour24': false,
        'cities': [
          'Los Angeles',
          'Johannesburg',
          'Singapore',
          'São Paulo',
          'New York',
          'Sydney',
        ],
      },
      'sun_moon': {'place': 'Lagos'},
      'pomodoro': {'onBreak': true, 'sessions': 4, 'minutes': 180},
      'habit_streak': {},
      'expense_snapshot': {},
      'battery_ring': {},
      'quick_toggles': {},
      'photo_slideshow': {},
      'favourite_contacts': {
        'contacts': [
          {'name': 'Ada Lovelace', 'phone': '1'},
          {'name': 'Grace Hopper', 'phone': '2'},
          {'name': 'Alan', 'phone': '3'},
          {'name': 'Katherine Johnson', 'phone': '4'},
        ],
      },
    };
    final misfits = <String>[];
    for (final entry in busy.entries) {
      for (final size
          in kWidgetCatalog.firstWhere((d) => d.id == entry.key).sizes) {
        for (final scale in const [1.0, 1.6]) {
          await _show(
            tester,
            entry.key,
            size,
            content: entry.value,
            textScale: scale,
          );
          final error = tester.takeException();
          if (error != null) {
            misfits.add('${entry.key} $size at ${scale}x: $error');
          }
        }
      }
    }
    expect(misfits, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('new widgets do not open on a zero', (tester) async {
    await _show(tester, 'habit_streak', '4x2');
    expect(find.text('Start today'), findsOneWidget);
    expect(find.textContaining('0 day'), findsNothing);
    await _show(tester, 'expense_snapshot', '4x2');
    expect(find.text('Tap to log what you spend'), findsOneWidget);
    await _show(
      tester,
      'countdown',
      '4x2',
      content: {
        'target': DateTime.now()
            .add(const Duration(days: 1, hours: 2))
            .toIso8601String(),
      },
    );
    expect(find.text('1 day to go'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
