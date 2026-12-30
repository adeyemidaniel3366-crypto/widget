import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widget/app/app.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/device/device_info.dart';
import 'package:widget/core/device/device_info_provider.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/theme/depth_button.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/editor_screen.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

class _FakeStorage implements AppStorage {
  String pixabayKey = '';
  Map<String, WidgetConfig> configs = {};
  List<String> myIds = [];

  @override
  Future<AppearanceSettings> loadAppearance() async =>
      const AppearanceSettings();
  @override
  Future<void> saveAppearance(AppearanceSettings settings) async {}
  @override
  Future<bool> loadOnboarded() async => true;
  @override
  Future<void> saveOnboarded(bool value) async {}
  @override
  Future<Map<String, WidgetConfig>> loadWidgetConfigs() async => configs;
  @override
  Future<void> saveWidgetConfig(WidgetConfig config) async =>
      configs[config.widgetId] = config;
  @override
  Future<List<String>> loadMyWidgetIds() async => myIds;
  @override
  Future<void> saveMyWidgetIds(List<String> ids) async => myIds = ids;
  @override
  Future<List<Map<String, Object?>>> loadFavourites() async => [];
  @override
  Future<void> saveFavourites(List<Map<String, Object?>> favourites) async {}
  @override
  Future<String> loadPixabayKey() async => '';
  @override
  Future<void> savePixabayKey(String key) async => pixabayKey = key;
  @override
  Future<String?> readCache(String key) async => null;
  @override
  Future<void> writeCache(String key, String value) async {}
  @override
  Future<void> clearCache() async {}
}

Widget _app(_FakeStorage storage, {List<String> myIds = const []}) {
  return ProviderScope(
    overrides: [
      storageProvider.overrideWithValue(storage),
      initialOnboardedProvider.overrideWithValue(true),
      initialMyWidgetsProvider.overrideWithValue(myIds),
    ],
    child: const WidgetApp(),
  );
}

class _FakeDeviceInfo implements DeviceInfoService {
  @override
  Future<DeviceInfo> fetch() async => const DeviceInfo(
    source: DeviceInfoSource.android,
    batteryLevel: 60,
    isCharging: false,
    storageFreeBytes: 34010000000,
    storageTotalBytes: 64000000000,
    deviceModel: 'NOTE Edge',
    androidVersion: '16',
    chip: 'MT6858V/ZA',
  );
}

void main() {
  group('corruption tolerance', () {
    test('config decode survives wrong-typed fields', () {
      final c = WidgetConfig.fromJson({
        'widgetId': 42,
        'mode': 7,
        'accent': 'purple',
        'background': [1, 2],
        'opacity': 'high',
        'cornerRadius': null,
        'size': '9x9',
        'content': 'nope',
      });
      expect(c.widgetId, 'unknown');
      expect(c.size, '4x2');
      expect(c.customOpacity, isNull);
      expect(c.customAccentArgb, isNull);
      expect(c.customMode, isNull);
      expect(c.content, isEmpty);
    });

    test('content sanitiser drops non-JSON values recursively', () {
      final c = WidgetConfig.fromJson({
        'widgetId': 'tasks',
        'content': {
          'items': [
            {'text': 'ok', 'done': true, 'bad': Object()},
          ],
          3: 'numeric key',
          'nan': double.nan,
        },
      });
      final items = c.content['items'] as List;
      expect((items.single as Map)['text'], 'ok');
      expect(c.content.containsKey('nan'), isTrue);
      expect(c.content['nan'], isNull);
      expect(() => jsonEncode(c.toJson()), returnsNormally);
    });

    test('appearance decode survives wrong-typed fields', () {
      final s = AppearanceSettings.fromJson({
        'mode': true,
        'seed': 'amber',
        'opacity': 'x',
        'dynamic': 'yes',
      });
      expect(s.mode, AppearanceMode.translucent);
      expect(s.translucentOpacity, 0);
      expect(s.dynamicColor, isTrue);
    });

    test('older saves keep choices and drop untouched defaults', () async {
      SharedPreferences.setMockInitialValues({
        'schema_version': 3,
        'appearance': jsonEncode({'mode': 'oled', 'opacity': 0.72}),
        'widget_configs': jsonEncode({
          'tasks': {
            'widgetId': 'tasks',
            'mode': 'white',
            'accent': 0xFFF0A202,
            'opacity': 1.0,
          },
          'countdown': {
            'widgetId': 'countdown',
            'mode': 'translucent',
            'accent': 0xFF6750A4,
            'opacity': 0.8,
          },
          'broken': 'nope',
        }),
      });
      final storage = await SharedPrefsStorage.create();
      final app = await storage.loadAppearance();
      expect(app.mode, AppearanceMode.oled);
      expect(app.translucentOpacity, 0);
      final configs = await storage.loadWidgetConfigs();
      expect(configs['tasks']!.customAccentArgb, isNull);
      expect(configs['tasks']!.customOpacity, isNull);
      expect(configs['tasks']!.mode, AppearanceMode.white);
      // Same see-through look as before the slider meant what it says.
      expect(configs['countdown']!.accentArgb, 0xFF6750A4);
      expect(configs['countdown']!.opacity, closeTo(0.464, 0.001));
    });

    test('one corrupt saved config does not wipe the rest', () async {
      SharedPreferences.setMockInitialValues({
        'widget_configs': jsonEncode({
          'tasks': const WidgetConfig(widgetId: 'tasks').toJson(),
          'broken': 'not a map',
          'also_broken': 17,
          'countdown': const WidgetConfig(widgetId: 'countdown').toJson(),
        }),
        'my_widgets': ['tasks', 'tasks', 'countdown'],
        'favourites': jsonEncode([
          {'id': '1'},
          'junk',
          {'id': '2'},
        ]),
      });
      final storage = await SharedPrefsStorage.create();
      final configs = await storage.loadWidgetConfigs();
      expect(configs.keys, containsAll(['tasks', 'countdown']));
      expect(await storage.loadMyWidgetIds(), ['tasks', 'countdown']);
      expect((await storage.loadFavourites()).length, 2);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('schema_version'), SharedPrefsStorage.schemaVersion);
    });

    test('overlapping config saves do not drop each other', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await SharedPrefsStorage.create();
      // Fire two saves without awaiting the first: saveWidgetConfig
      // is load-modify-write on one JSON blob, so unserialized writes
      // can read the same snapshot and the second write wins, losing
      // the first widget's config.
      final first = storage.saveWidgetConfig(
        const WidgetConfig(widgetId: 'tasks'),
      );
      final second = storage.saveWidgetConfig(
        const WidgetConfig(widgetId: 'countdown'),
      );
      await Future.wait([first, second]);
      final configs = await storage.loadWidgetConfigs();
      expect(configs.keys, containsAll(['tasks', 'countdown']));
    });

    test('expense totals survive corrupt entries', () {
      final totals = expenseTotals([
        {'amount': 'lots', 'date': 5},
        {'amount': 100, 'date': DateTime.now().toIso8601String()},
      ], DateTime.now());
      expect(totals.today, 100);
    });
  });

  group('validators', () {
    test('image URL validation', () {
      expect(isValidImageUrl('https://example.com/a.jpg'), isTrue);
      expect(isValidImageUrl('http://example.com'), isTrue);
      expect(isValidImageUrl('ftp://example.com/a.jpg'), isFalse);
      expect(isValidImageUrl('not a url'), isFalse);
      expect(isValidImageUrl('javascript:alert(1)'), isFalse);
    });

    test('phone validation', () {
      expect(isValidPhone('+234 801 234 5678'), isTrue);
      expect(isValidPhone(''), isTrue);
      expect(isValidPhone('call me'), isFalse);
    });

    test('hex colour parsing is strict', () {
      expect(parseHexColor('#F0A202'), 0xFFF0A202);
      expect(parseHexColor('6750A4'), 0xFF6750A4);
      expect(parseHexColor('#GGGGGG'), isNull);
      expect(parseHexColor('#12345'), isNull);
      expect(parseHexColor('##123456'), isNull);
    });
  });

  testWidgets('DepthButton is a real button with 48dp target', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DepthButton(
              label: 'Save',
              compact: true,
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Save'), findsOneWidget);
    final size = tester.getSize(find.byType(DepthButton));
    expect(size.height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Save'));
    expect(taps, 1);
  });

  testWidgets('gallery search empty state can clear', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_FakeStorage()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField).first, 'zzzznope');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('No widgets match that search.'), findsOneWidget);
    await tester.tap(find.text('Clear search and filters'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Stacked Clock'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('gallery survives 2x text scaling without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: _app(_FakeStorage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('my widgets delete offers undo restoring position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(_FakeStorage(), myIds: ['tasks', 'countdown']),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.bySemanticsLabel('My widgets'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tasks'), findsWidgets);
    await tester.tap(find.byTooltip('Remove Tasks'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tasks removed'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Remove Tasks'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('editor warns about unsaved changes on back', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageProvider.overrideWithValue(_FakeStorage())],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EditorScreen(widgetId: 'tasks'),
                    ),
                  ),
                  child: const Text('Open editor'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    // Type into a content field to dirty the draft.
    await tester.enterText(find.byType(TextField).first, 'Changed task');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('Back'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Unsaved changes'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tasks face ticks and quick toggles never fake a state', (
    tester,
  ) async {
    ContentMap? latest;
    final design = widgetById('tasks');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceInfoServiceProvider.overrideWithValue(_FakeDeviceInfo()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WidgetPreview(
              design: design,
              config: const WidgetConfig(widgetId: 'tasks'),
              onContentChanged: (c) => latest = c,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Pick up parcel'));
    await tester.pump();
    final items = cMaps(latest!, 'items');
    expect(items[1]['done'], isTrue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceInfoServiceProvider.overrideWithValue(_FakeDeviceInfo()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WidgetPreview(
              design: widgetById('quick_toggles'),
              config: const WidgetConfig(widgetId: 'quick_toggles'),
              onContentChanged: (c) => latest = c,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    latest = null;
    await tester.tap(find.text('Wi-Fi'));
    await tester.pump();
    // Android owns these switches: a tap must not store a made-up state.
    expect(latest, isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
