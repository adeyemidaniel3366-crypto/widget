import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/app/nav_tiles.dart';
import 'package:widget/core/platform/device_data.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/theme/expressive_theme.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/content_editor.dart';
import 'package:widget/features/widgets/presentation/faces/action_faces.dart';
import 'package:widget/features/widgets/presentation/faces/time_faces.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

const _data = MethodChannel('material0/device_data');
const _actions = MethodChannel('material0/actions');

/// 1x1 PNG standing in for icons and album art.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9'
  'awAAAABJRU5ErkJggg==',
);

/// Plays the part of MainActivity: answers with [phone], records calls.
List<MethodCall> _phone(Map<String, Object?> phone) {
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channel in [_data, _actions]) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return phone[call.method];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }
  return calls;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _face(
  WidgetTester tester,
  String id, {
  String size = '4x2',
  ContentMap content = const {},
  void Function(ContentMap)? onChanged,
  AppearanceMode mode = AppearanceMode.oled,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: size == '2x2' ? 180 : 360,
            child: WidgetPreview(
              design: widgetById(id),
              config: WidgetConfig(
                widgetId: id,
                mode: mode,
                size: size,
                content: content,
              ),
              onContentChanged: onChanged,
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const allAccess = {
    'calendar': true,
    'location': true,
    'activity': true,
    'media': true,
  };

  testWidgets('steps come from the phone, or offer to connect', (tester) async {
    _phone({'getPermissionStatus': allAccess, 'getDeviceSteps': 6120});
    await _face(tester, 'steps_activity', content: {'steps': 7248});
    expect(find.text('6,120'), findsOneWidget);
    expect(find.textContaining('7,248'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    final calls = _phone({
      'getPermissionStatus': const {'activity': false},
      'requestActivityPermission': true,
    });
    await _face(tester, 'steps_activity');
    await tester.tap(find.text('Your steps today'));
    await _settle(tester);
    expect(calls.map((c) => c.method), contains('requestActivityPermission'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('music shows and controls what the phone is playing', (
    tester,
  ) async {
    final calls = _phone({
      'getPermissionStatus': allAccess,
      'getNowPlaying': const {
        'hasAccess': true,
        'hasSession': true,
        'title': 'Real Song',
        'artist': 'Real Artist',
        'app': 'Player',
        'playing': true,
        'durationSeconds': 200,
        'positionSeconds': 65,
      },
      'getNowPlayingArt': _png,
      'sendMediaKey': true,
    });
    for (final size in const ['2x2', '4x2', '4x4']) {
      await _face(tester, 'now_playing', size: size);
      expect(find.text('Real Song'), findsOneWidget);
      // Small widgets only have room for the words, as on Android.
      expect(find.byType(Image), size == '2x2' ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull, reason: size);
      if (size != '4x4') await tester.pumpWidget(const SizedBox());
    }
    await tester.tap(find.byTooltip('Pause'));
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(
      [
        for (final c in calls)
          if (c.method == 'sendMediaKey') (c.arguments as Map)['command'],
      ],
      ['pause', 'next'],
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without access music asks to connect, never invents a track', (
    tester,
  ) async {
    _phone({
      'getNowPlaying': const {'hasAccess': false, 'hasSession': false},
    });
    await _face(
      tester,
      'now_playing',
      content: {
        'tracks': ['Golden Hour|Kofi|3:30'],
      },
    );
    expect(find.text('Tap to connect it.'), findsOneWidget);
    expect(find.textContaining('Golden Hour'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shortcuts use installed apps and open them', (tester) async {
    final calls = _phone({
      'getDefaultApps': const [
        {'label': 'Phone', 'packageName': 'com.example.dialer'},
      ],
      'getAppIcon': _png,
      'launchApp': true,
    });
    // Labels typed in older versions have no app behind them.
    await _face(
      tester,
      'app_shortcuts',
      content: {
        'apps': ['Maps', 'Notes'],
      },
    );
    expect(find.text('Notes'), findsNothing);
    await tester.tap(find.text('Phone'));
    await tester.pump();
    final launch = calls.singleWhere((c) => c.method == 'launchApp');
    expect((launch.arguments as Map)['packageName'], 'com.example.dialer');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('search finds phone apps and the web', (tester) async {
    final calls = _phone({
      'getInstalledApps': const [
        {'label': 'Camera', 'packageName': 'com.example.camera'},
        {'label': 'Mail', 'packageName': 'com.example.mail'},
      ],
      'launchApp': true,
      'webSearch': true,
    });
    await _face(tester, 'search_bar');
    await tester.tap(find.text('Search Google'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'cam');
    await _settle(tester);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Mail'), findsNothing);
    await tester.tap(find.text('Search Google for “cam”'));
    await _settle(tester);
    final web = calls.singleWhere((c) => c.method == 'webSearch');
    expect(web.arguments, {'query': 'cam', 'engine': 'google', 'browser': ''});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('search uses the chosen engine and browser', (tester) async {
    final calls = _phone({'webSearch': true, 'canVoiceSearch': true});
    await _face(
      tester,
      'search_bar',
      content: {'engine': 'duckduckgo', 'browser': 'org.mozilla.firefox'},
    );
    expect(find.text('Search DuckDuckGo'), findsOneWidget);
    // The phone can listen, so the microphone shows.
    await tester.tap(find.bySemanticsLabel('Voice search'));
    await tester.pump();
    expect(calls.where((c) => c.method == 'openVoiceSearch'), hasLength(1));

    await tester.tap(find.text('Search DuckDuckGo'));
    await _settle(tester);
    // The keyboard's Search key searches too.
    await tester.enterText(find.byType(TextField), 'red shoes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _settle(tester);
    final web = calls.singleWhere((c) => c.method == 'webSearch');
    expect(web.arguments, {
      'query': 'red shoes',
      'engine': 'duckduckgo',
      'browser': 'org.mozilla.firefox',
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an address opens, and the Google app searches Google', (
    tester,
  ) async {
    _phone({'webSearch': true});
    await _face(
      tester,
      'search_bar',
      content: {'engine': 'bing', 'browser': kGoogleApp, 'mic': true},
    );
    expect(find.text('Search Google'), findsOneWidget);
    // Nothing can listen on this phone: no microphone.
    expect(find.bySemanticsLabel('Voice search'), findsNothing);
    await tester.tap(find.text('Search Google'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'wikipedia.org');
    await _settle(tester);
    expect(find.text('Open wikipedia.org'), findsOneWidget);
    expect(looksLikeAddress('what is example.com'), isFalse);
    expect(looksLikeAddress('3.14'), isFalse);
    expect(looksLikeAddress('news.bbc.co.uk/sport'), isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the editor offers the phone browsers and engines', (
    tester,
  ) async {
    _phone({
      'getBrowsers': const [
        {
          'label': 'Chrome',
          'packageName': 'com.android.chrome',
          'default': true,
        },
        {'label': 'Firefox', 'packageName': 'org.mozilla.firefox'},
        {'label': 'Google app', 'packageName': kGoogleApp},
      ],
    });
    ContentMap? changed;
    Future<void> show(ContentMap content) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ContentEditor(
                  widgetId: 'search_bar',
                  content: contentFor('search_bar', content),
                  onChanged: (c) => changed = c,
                ),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
    }

    await show(const {});
    expect(find.text('Chrome (default)'), findsOneWidget);
    for (final name in [...kSearchEngines.values, 'Firefox', 'Google app']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await tester.tap(find.text('Firefox'));
    expect(changed, {'browser': 'org.mozilla.firefox'});
    await tester.tap(find.text('Ecosia'));
    expect(changed, {'engine': 'ecosia'});
    await tester.tap(find.text('Voice search button'));
    expect(changed, {'mic': false});
    // The Google app has no engine to choose.
    await show(const {'browser': kGoogleApp});
    expect(find.text('Search with'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('photo frame is filled from the gallery', (tester) async {
    _phone({
      'pickImages': ['/data/photo_1.jpg'],
    });
    ContentMap? saved;
    await _face(tester, 'photo_frame', onChanged: (c) => saved = c);
    await tester.tap(find.text('Choose a photo'));
    await _settle(tester);
    expect(saved!['url'], '/data/photo_1.jpg');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('slideshow takes several photos at once', (tester) async {
    final calls = _phone({
      'pickImages': ['/data/a.jpg', '/data/b.jpg'],
    });
    ContentMap? saved;
    await _face(tester, 'photo_slideshow', onChanged: (c) => saved = c);
    await tester.tap(find.text('Choose a photo'));
    await _settle(tester);
    expect(saved!['urls'], ['/data/a.jpg', '/data/b.jpg']);
    expect((calls.last.arguments as Map)['max'], greaterThan(1));
    // A tap shows the next one, as on the home screen.
    await tester.tap(find.byType(WidgetPreview));
    await tester.pump();
    expect(saved!['index'], 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('device-fed editors have nothing to type but settings', (
    tester,
  ) async {
    _phone(const {});
    const fields = {
      'today_glance': 0,
      'month_calendar': 0,
      'weather_now': 1, // another city
      'photo_frame': 1, // caption
      'photo_slideshow': 0,
      'now_playing': 0,
      'favourite_contacts': 0,
      'app_shortcuts': 0,
      'steps_activity': 1, // daily goal
      'sun_moon': 0,
    };
    for (final entry in fields.entries) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(entry.key),
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ContentEditor(
                  widgetId: entry.key,
                  content: contentFor(entry.key, const {}),
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byType(TextField),
        findsNWidgets(entry.value),
        reason: entry.key,
      );
      expect(tester.takeException(), isNull, reason: entry.key);
    }
    await tester.pumpWidget(const SizedBox());
  });

  group('calendar', () {
    final now = DateTime(2026, 12, 29, 10);
    DeviceCalendarEvent event(
      String t,
      DateTime s,
      DateTime e, [
      bool a = false,
    ]) => DeviceCalendarEvent(title: t, start: s, end: e, allDay: a);

    test('next event skips finished ones and prefers a timed one today', () {
      final events = [
        event('Done', DateTime(2026, 12, 29, 8), DateTime(2026, 12, 29, 9)),
        event('Holiday', DateTime(2026, 12, 29), DateTime(2026, 12, 30), true),
        event('Call', DateTime(2026, 12, 29, 14), DateTime(2026, 12, 29, 15)),
      ];
      expect(nextCalendarEvent(events, now)!.title, 'Call');
      expect(nextCalendarEvent(events.sublist(0, 2), now)!.title, 'Holiday');
      expect(nextCalendarEvent(events.sublist(0, 1), now), isNull);
    });

    test('times read naturally', () {
      final today = event(
        '',
        DateTime(2026, 12, 29, 14, 5),
        DateTime(2026, 12, 29, 15),
      );
      final on = event(
        '',
        DateTime(2026, 12, 29, 9),
        DateTime(2026, 12, 29, 11),
      );
      final next = event(
        '',
        DateTime(2026, 12, 30, 9),
        DateTime(2026, 12, 30, 10),
      );
      expect(eventTimeLabel(today, now), '14:05');
      expect(eventTimeLabel(on, now), 'Now, until 11:00');
      expect(eventTimeLabel(next, now), 'Tomorrow, 09:00');
    });

    test('all-day events keep their date in every time zone', () {
      final e = DeviceCalendarEvent.fromMap({
        'title': 'Holiday',
        'startMs': DateTime.utc(2026, 12, 25).millisecondsSinceEpoch,
        'endMs': DateTime.utc(2026, 12, 26).millisecondsSinceEpoch,
        'allDay': true,
      })!;
      expect(e.start, DateTime(2026, 12, 25));
    });
  });

  test('world clock follows daylight saving when the phone supplies it', () {
    final utc = DateTime.utc(2026, 7, 1, 12);
    expect(cityTime('London', utc).hour, 12);
    expect(cityTime('London', utc, {'Europe/London': 60}).hour, 13);
    expect(cityOffsetLabel('Mumbai'), 'UTC+5:30');
    expect(kCityZones.keys, containsAll(kWorldCities.keys));
  });

  test('translucent text stays readable on any wallpaper', () {
    for (final wallpaper in const [
      Color(0xFFFFFFFF),
      Color(0xFFF0A202),
      Color(0xFF7FA8D0),
      Color(0xFF101418),
    ]) {
      for (final opacity in const [0.0, 0.3, 0.72, 1.0]) {
        final s = AppearanceSettings(translucentOpacity: opacity);
        final scheme = expressiveTheme(s, dark: true).colorScheme;
        final behind = Color.alphaBlend(
          kBackdropInk.withValues(alpha: s.scrimOver(wallpaper)),
          wallpaper,
        );
        for (final ink in [scheme.onSurface, scheme.onSurfaceVariant]) {
          for (final glass in [
            Colors.transparent,
            scheme.surfaceContainerLow,
            scheme.surfaceContainerHigh,
            scheme.surfaceContainerHighest,
          ]) {
            final panel = Color.alphaBlend(glass, behind);
            expect(
              contrastRatio(ink.toARGB32(), panel.toARGB32()),
              greaterThanOrEqualTo(4.5),
              reason: '$wallpaper, opacity $opacity on $glass',
            );
          }
        }
      }
    }
    // A dark wallpaper is left almost alone at 0 opacity.
    expect(
      const AppearanceSettings().scrimOver(const Color(0xFF101418)),
      lessThan(0.25),
    );
  });

  testWidgets('navigation is separate square tiles with labels for all', (
    tester,
  ) async {
    int? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: NavTiles(
            selected: 0,
            onSelected: (i) => tapped = i,
            items: const [
              NavTileItem('Widgets', Icons.widgets_outlined, Icons.widgets),
              NavTileItem('Settings', Icons.settings_outlined, Icons.settings),
            ],
          ),
        ),
      ),
    );
    final a = tester.getRect(find.byType(AnimatedContainer).first);
    final b = tester.getRect(find.byType(AnimatedContainer).last);
    expect(a.width, a.height);
    expect(a.width, greaterThanOrEqualTo(48));
    expect(b.left - a.right, NavTiles.gap);
    expect(find.text('Settings'), findsNothing);
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Settings'));
    expect(tapped, 1);
  });
}
