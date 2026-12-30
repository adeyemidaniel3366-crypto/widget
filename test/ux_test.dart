import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/app/app.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/theme/depth_button.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/editor_screen.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

class _FakeStorage implements AppStorage {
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
      configs[config.instanceId] = config;
  @override
  Future<List<String>> loadMyWidgetIds() async => myIds;
  @override
  Future<void> saveMyWidgetIds(List<String> ids) async => myIds = ids;
  @override
  Future<List<Map<String, Object?>>> loadFavourites() async => [];
  @override
  Future<void> saveFavourites(List<Map<String, Object?>> favourites) async {}
  @override
  Future<String?> readCache(String key) async => null;
  @override
  Future<void> writeCache(String key, String value) async {}
  @override
  Future<void> clearCache() async {}
}

Widget _app(
  _FakeStorage storage, {
  List<String> myIds = const [],
  AppearanceMode mode = AppearanceMode.system,
}) {
  return ProviderScope(
    overrides: [
      storageProvider.overrideWithValue(storage),
      initialOnboardedProvider.overrideWithValue(true),
      initialMyWidgetsProvider.overrideWithValue(myIds),
      initialAppearanceProvider.overrideWithValue(
        AppearanceSettings(mode: mode),
      ),
    ],
    child: const WidgetApp(),
  );
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  test('accent text uses whichever of ink or white reads better', () {
    for (final c in kAccentSeeds) {
      final ink = contrastRatio(c.toARGB32(), 0xFF1A1203);
      final white = contrastRatio(c.toARGB32(), 0xFFFFFFFF);
      final chosen = contrastRatio(c.toARGB32(), readableOn(c).toARGB32());
      expect(chosen, ink > white ? ink : white, reason: '$c');
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('screens use the exact chosen accent ($brightness)', (
      tester,
    ) async {
      _size(tester, const Size(390, 844));
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(_app(_FakeStorage()));
      await _settle(tester);
      final theme = Theme.of(tester.element(find.text('Material 0')));
      expect(theme.colorScheme.primary, kDefaultAccent);
      expect(theme.brightness, brightness);
      await tester.pumpWidget(const SizedBox());
    });
  }

  // A clock face has nothing to tap, so the whole card used to become one
  // item that read out the time, the name and "Add" in one go.
  testWidgets('each Add button is its own item for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_app(_FakeStorage()));
    await _settle(tester);
    final buttons = find.widgetWithText(DepthButton, 'Add');
    expect(buttons, findsAtLeastNWidgets(2));
    for (var i = 0; i < buttons.evaluate().length; i++) {
      expect(
        tester.getSemantics(buttons.at(i)),
        isSemantics(label: 'Add', isButton: true, hasTapAction: true),
      );
    }
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('deep links open their own screen', (tester) async {
    _size(tester, const Size(390, 844));
    tester.platformDispatcher.defaultRouteNameTestValue = '/editor/countdown';
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(_app(_FakeStorage()));
    await _settle(tester);
    // Debug-only notice from MaterialApp's outer navigator, which does
    // not know go_router's paths. GoRouter still handles the link.
    expect(
      '${tester.takeException()}',
      contains('Could not navigate to initial route'),
    );
    expect(find.byType(EditorScreen), findsOneWidget);
    // Nothing to pop, so the editor offers a way home.
    await tester.tap(find.byTooltip('All widgets'));
    await _settle(tester);
    expect(find.text('Material 0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('DepthButton springs back after a tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: DepthButton(label: 'Go', onPressed: () {}),
        ),
      ),
    );
    Matrix4? transform() => tester
        .widget<AnimatedContainer>(find.byType(AnimatedContainer))
        .transform;
    final rest = transform();
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(transform(), rest);
  });

  testWidgets('2x2 preview is square, not stretched', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: WidgetPreview(
              design: widgetById('tasks'),
              config: const WidgetConfig(widgetId: 'tasks', size: '2x2'),
            ),
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(AnimatedContainer).first);
    expect(size.width / size.height, closeTo(1, 0.1));
  });

  testWidgets('editor preview stays visible while controls scroll', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_app(_FakeStorage()));
    await _settle(tester);
    await tester.tap(find.text('Add').first);
    await _settle(tester);
    // Scope to the editor: the gallery route is still mounted below.
    final preview = find.byType(WidgetPreview).last;
    final before = tester.getRect(preview);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await _settle(tester);
    expect(tester.getRect(preview), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('duplicate lands beside the original; reset can be undone', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    final storage = _FakeStorage();
    await tester.pumpWidget(_app(storage, myIds: ['tasks', 'countdown']));
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('My widgets'));
    await _settle(tester);

    await tester.tap(find.byTooltip('More for Tasks'));
    await _settle(tester);
    await tester.tap(find.text('Duplicate'));
    await _settle(tester);
    expect(storage.myIds, hasLength(3));
    expect(storage.myIds[1], startsWith('tasks_'));
    expect(find.text('Tasks (copy)'), findsOneWidget);

    await tester.tap(find.text('Pick up parcel').first);
    await _settle(tester);
    final edited = storage.configs['tasks']!.encode();
    await tester.tap(find.byTooltip('More for Tasks'));
    await _settle(tester);
    await tester.tap(find.text('Reset to defaults'));
    await _settle(tester);
    expect(storage.configs['tasks']!.encode(), isNot(edited));
    await tester.tap(find.text('Undo'));
    await _settle(tester);
    expect(storage.configs['tasks']!.encode(), edited);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (mode, background) in const [
    (AppearanceMode.white, Color(0xFFFFFFFF)),
    (AppearanceMode.oled, Color(0xFF000000)),
    (AppearanceMode.translucent, Color(0x00000000)),
  ]) {
    testWidgets('switching to ${mode.name} repaints the page behind the '
        'text', (tester) async {
      _size(tester, const Size(412, 915));
      await tester.pumpWidget(_app(_FakeStorage()));
      await _settle(tester);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await _settle(tester);
      await tester.tap(find.text(mode.label));
      await _settle(tester);

      final theme = Theme.of(tester.element(find.text('Appearance')));
      expect(theme.scaffoldBackgroundColor, background);
      expect(
        theme.brightness,
        mode == AppearanceMode.white ? Brightness.light : Brightness.dark,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the app accent recolours widgets, except customised ones', (
    tester,
  ) async {
    _size(tester, const Size(412, 915));
    final storage = _FakeStorage();
    await tester.pumpWidget(_app(storage, mode: AppearanceMode.translucent));
    await _settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WidgetApp)),
    );
    WidgetPreview preview(String id) =>
        tester.widget(find.byKey(ValueKey('face-$id')));
    expect(preview('stacked_clock').config.opacity, 0.3);

    const pink = 0xFFE91E63;
    container
        .read(widgetConfigsProvider.notifier)
        .save(const WidgetConfig(widgetId: 'today_glance', accentArgb: pink));
    container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(seedColor: Color(0xFF1A73E8)));
    await _settle(tester);
    expect(preview('stacked_clock').config.accentArgb, 0xFF1A73E8);
    expect(preview('today_glance').config.accentArgb, pink);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a widget background can fade to nothing', (tester) async {
    _size(tester, const Size(412, 915));
    for (final mode in AppearanceMode.values) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: WidgetPreview(
                design: widgetById('countdown'),
                config: WidgetConfig(
                  widgetId: 'countdown',
                  mode: mode,
                  opacity: 0,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final box =
          tester
                  .widget<AnimatedContainer>(
                    find
                        .descendant(
                          of: find.byType(WidgetPreview),
                          matching: find.byType(AnimatedContainer),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      final fills = [?box.color, ...?box.gradient?.colors];
      expect(fills, isNotEmpty);
      expect(fills.every((c) => c.a == 0), isTrue, reason: mode.name);
      expect(box.border, isNull, reason: mode.name);
    }
  });
}
