import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widget/app/app.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/features/native_widgets/native_widget_bridge.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/chooser_screen.dart';
import 'package:widget/features/widgets/presentation/editor_screen.dart';
import 'package:widget/features/widgets/presentation/my_widgets_screen.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

/// Stands in for Android's side of home_widget.
class _HomeScreen {
  final data = <String, Object?>{};
  final pinned = <String>[];
  bool canPin = true;

  /// The widget whose tap opened the app.
  Map<String, Object?>? opened;

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('home_widget'), (
        call,
      ) async {
        final args = call.arguments is Map ? call.arguments as Map : const {};
        switch (call.method) {
          case 'saveWidgetData':
            data['${args['id']}'] = args['data'];
            return true;
          case 'getWidgetData':
            return data['${args['id']}'];
        }
        return null;
      })
      ..setMockMethodCallHandler(const MethodChannel('material0/actions'), (
        call,
      ) async {
        switch (call.method) {
          case 'takeOpenedSlot':
            final slot = opened;
            opened = null;
            return slot;
          case 'pinWidget' when canPin:
            final args = call.arguments as Map;
            pinned.add('${args['size']} ${args['instance']}');
            return true;
        }
        return false;
      });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('material0/actions'),
        null,
      ),
    );
  }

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
        initialOnboardedProvider.overrideWithValue(true),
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
    expect(home.pinned, ['4x2 weather_now']);
    expect(home.config('weather_now_config')['widgetId'], 'weather_now');

    // A launcher that cannot be asked gets instructions instead.
    home.canPin = false;
    await tester.tap(find.text('Add to home screen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('drag the 4×2 widget'), findsOneWidget);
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

  testWidgets('a copy has a look and content of its own', (tester) async {
    final container = await start(tester);
    final configs = container.read(widgetConfigsProvider.notifier);
    const note = WidgetConfig(
      widgetId: 'pinned_note',
      content: {'body': 'original'},
    );
    configs.save(note);
    final copy = configs.duplicate(note.copyWith(content: {'body': 'copy'}));
    await tester.pump();
    Object? body(String id) =>
        (home.config('${id}_config')['content']! as Map)['body'];
    configs.save(note.copyWith(content: {'body': 'original, edited'}));
    await tester.pump();
    await restyleNativeWidgets(
      container.read(widgetConfigsProvider),
      const AppearanceSettings(),
    );
    expect(body('pinned_note'), 'original, edited');
    expect(body(copy.instanceId), 'copy');
    // Kotlin finds the design to draw by this.
    expect(home.config('${copy.instanceId}_config')['widgetId'], 'pinned_note');
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> comeBack(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
  }

  for (final (size, count) in [('2x2', 24), ('4x2', 25), ('4x4', 22)]) {
    testWidgets('a blank $size widget offers only widgets of that size', (
      tester,
    ) async {
      // Tall enough to build the whole list at once.
      tester.view
        ..physicalSize = const Size(400, 12000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = await start(tester);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: ChooserScreen(size: size, slot: 5)),
        ),
      );
      await settle(tester);
      expect(find.text('Use'), findsNWidgets(count));
      final shown = tester.widgetList<WidgetPreview>(
        find.byType(WidgetPreview),
      );
      expect(shown.map((p) => p.config.size).toSet(), {size});
      expect(shown.every((p) => p.design.sizes.contains(size)), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('tapping a blank widget fills it, and later changes it', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await start(tester);
    home.opened = {'slot': 5, 'size': '2x2', 'instance': null};
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const WidgetApp()),
    );
    await settle(tester);
    expect(find.text('Choose a widget'), findsOneWidget);
    expect(find.text('For the 2×2 space on your home screen'), findsOneWidget);

    // Another blank one tapped instead replaces the chooser.
    home.opened = {'slot': 6, 'size': '4x4', 'instance': null};
    await comeBack(tester);
    expect(find.text('Choose a widget'), findsOneWidget);
    expect(find.text('For the 4×4 space on your home screen'), findsOneWidget);

    // The first large one. Tapping its picture chooses it too.
    await tester.tapAt(
      tester.getCenter(find.byType(ChooserScreen)) - const Offset(0, 150),
    );
    await settle(tester);
    expect(home.data['slot_6'], 'month_calendar');
    expect(home.data.containsKey('slot_5'), isFalse);
    expect(home.config('month_calendar_config')['widgetId'], 'month_calendar');
    expect(container.read(myWidgetsProvider), ['month_calendar']);
    // Then it can be set up, and is already on the home screen.
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.text('Add to home screen'), findsNothing);
    expect(
      tester.widget<WidgetPreview>(find.byType(WidgetPreview).last).config.size,
      '4x4',
    );

    await tester.tap(find.text('Change widget'));
    await settle(tester);
    expect(find.text('For the 4×4 space on your home screen'), findsOneWidget);

    // Tapping one that shows something opens it, with what was ticked
    // there in the meantime.
    home
      ..data['water_tracker_config'] = jsonEncode({
        'widgetId': 'water_tracker',
        'content': {'day': todayKey(DateTime.now()), 'count': 7},
        'touched': true,
      })
      ..opened = {'slot': 6, 'size': '4x4', 'instance': 'water_tracker'};
    await comeBack(tester);
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.text('7 of 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the gallery shows every size, and adds the one shown', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await start(tester);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const WidgetApp()),
    );
    await settle(tester);
    Set<String> sizes() => {
      for (final p in tester.widgetList<WidgetPreview>(
        find.byType(WidgetPreview),
      ))
        p.config.size,
    };
    expect(sizes(), {'4x2'});
    await tester.tap(find.text('2×2'));
    await settle(tester);
    expect(sizes(), {'2x2'});
    await tester.tap(find.text('Add').first);
    await settle(tester);
    await tester.tap(find.text('Add to home screen'));
    await settle(tester);
    expect(home.pinned, ['2x2 stacked_clock']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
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
