import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/features/native_widgets/native_widget_bridge.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/my_widgets_screen.dart';

/// Stands in for Android's side of home_widget.
class _HomeScreen {
  final data = <String, Object?>{};
  final pinned = <String>[];
  bool canPin = true;

  void install(WidgetTester tester) =>
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('home_widget'),
        (call) async {
          final args = call.arguments is Map ? call.arguments as Map : const {};
          switch (call.method) {
            case 'saveWidgetData':
              data['${args['id']}'] = args['data'];
              return true;
            case 'getWidgetData':
              return data['${args['id']}'];
            case 'isRequestPinWidgetSupported':
              return canPin;
            case 'requestPinWidget':
              pinned.add('${args['qualifiedAndroidName']}');
          }
          return null;
        },
      );

  Map<String, Object?> config(String key) =>
      (jsonDecode(data[key]! as String) as Map).cast<String, Object?>();
}

void main() {
  late _HomeScreen home;
  late SharedPrefsStorage storage;

  Future<ProviderContainer> start(
    WidgetTester tester, {
    List<String> mine = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    storage = await SharedPrefsStorage.create();
    home = _HomeScreen()..install(tester);
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage),
        initialMyWidgetsProvider.overrideWithValue(mine),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  testWidgets('My widgets puts a saved widget on the home screen', (
    tester,
  ) async {
    final container = await start(tester, mine: ['weather_now']);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MyWidgetsScreen()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Add to home screen'));
    await tester.pump();
    expect(home.pinned, ['com.example.widget.WeatherNowWidgetReceiver']);
    expect(home.config('weather_now_config')['widgetId'], 'weather_now');

    // A launcher that cannot be asked gets instructions instead.
    home.canPin = false;
    await tester.tap(find.text('Add to home screen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('choose Weather Now'), findsOneWidget);
    expect(home.pinned, hasLength(1));
  });

  testWidgets('a glass counted on the home screen reaches the app', (
    tester,
  ) async {
    final container = await start(tester);
    final configs = container.read(widgetConfigsProvider.notifier)
      ..save(
        const WidgetConfig(
          widgetId: 'water_tracker',
          accentArgb: 0xFF00AACC,
          content: {'goal': 6},
        ),
      );
    await tester.pump();
    final onScreen = home.config('water_tracker_config');
    expect((onScreen['content']! as Map)['goal'], 6);

    // What the + button does in Kotlin.
    final today = todayKey(DateTime.now());
    (onScreen['content']! as Map)
      ..['day'] = today
      ..['count'] = 3;
    home.data['water_tracker_config'] = jsonEncode({
      ...onScreen,
      'touched': true,
    });

    // A background refresh in between keeps the count and the mark.
    await restyleNativeWidgets(
      container.read(widgetConfigsProvider),
      const AppearanceSettings(),
    );
    expect(home.config('water_tracker_config')['touched'], isTrue);

    await configs.syncFromHomeScreen();
    await tester.pump();
    final saved = container.read(widgetConfigsProvider)['water_tracker']!;
    expect(waterToday(saved.content, DateTime.now()), 3);
    expect(saved.customAccentArgb, 0xFF00AACC);
    expect(home.config('water_tracker_config')['touched'], isNull);
  });

  testWidgets('saving a copy leaves the placed widget alone', (tester) async {
    final container = await start(tester);
    final configs = container.read(widgetConfigsProvider.notifier);
    const note = WidgetConfig(
      widgetId: 'pinned_note',
      content: {'body': 'original'},
    );
    configs.save(note);
    await tester.pump();
    final copy = configs.duplicate(note.copyWith(content: {'body': 'copy'}));
    await tester.pump();
    Object? body() =>
        (home.config('pinned_note_config')['content']! as Map)['body'];
    expect(body(), 'original');

    // Once the copy is the one placed, it is the one that updates.
    await NativeWidgetBridge(nativeWidgetTarget('pinned_note')!)
        .publishConfig(copy);
    configs.save(note.copyWith(content: {'body': 'original, edited'}));
    await tester.pump();
    expect(body(), 'copy');
    await restyleNativeWidgets(
      container.read(widgetConfigsProvider),
      const AppearanceSettings(),
    );
    expect(body(), 'copy');
  });

  test('water starts again each day', () {
    final c = {'day': '2026-12-29', 'count': 5};
    expect(waterToday(c, DateTime(2026, 12, 29, 23, 59)), 5);
    expect(waterToday(c, DateTime(2026, 12, 30)), 0);
  });

  test('year progress runs from 0 to 1', () {
    final start = yearProgress(DateTime(2026));
    expect((start.year, start.month, start.daysLeft), (0, 0, 364));
    final middle = yearProgress(DateTime(2026, 7, 2, 12));
    expect(middle.year, closeTo(0.5, 0.001));
    final end = yearProgress(DateTime(2028, 12, 31, 23, 59));
    expect(end.year, closeTo(1, 0.001));
    expect(end.daysLeft, 0);
    expect(yearProgress(DateTime(2026, 12, 28)).week, 0); // A Monday.
  });
}
