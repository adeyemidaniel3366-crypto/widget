import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/presentation/my_widgets_screen.dart';

class _FakeStorage implements AppStorage {
  List<String> myIds = [];
  Map<String, WidgetConfig> configs = {};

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
  Future<void> saveMyWidgetIds(List<String> ids) async => myIds = [...ids];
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

ProviderContainer _container(
  _FakeStorage storage, {
  List<String> mine = const [],
  Map<String, WidgetConfig> configs = const {},
}) {
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWithValue(storage),
      initialMyWidgetsProvider.overrideWithValue(mine),
      initialConfigsProvider.overrideWithValue(configs),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('MyWidgetsNotifier reorder', () {
    test('drag reorder moves and persists the new order', () async {
      final storage = _FakeStorage();
      final container = _container(
        storage,
        mine: ['tasks', 'countdown', 'pinned_note'],
      );
      final notifier = container.read(myWidgetsProvider.notifier);

      // onReorderItem semantics: newIndex is the final position.
      notifier.reorder(0, 1);
      expect(container.read(myWidgetsProvider), [
        'countdown',
        'tasks',
        'pinned_note',
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(storage.myIds, ['countdown', 'tasks', 'pinned_note']);

      // Moving up reports the plain target index.
      notifier.reorder(2, 0);
      expect(container.read(myWidgetsProvider), [
        'pinned_note',
        'countdown',
        'tasks',
      ]);

      // No-op and out-of-range reorders change nothing.
      notifier.reorder(1, 1);
      notifier.reorder(9, 0);
      expect(container.read(myWidgetsProvider), [
        'pinned_note',
        'countdown',
        'tasks',
      ]);
    });

    test('moveBy clamps at both ends and persists', () async {
      final storage = _FakeStorage();
      final container = _container(storage, mine: ['a', 'b', 'c']);
      final notifier = container.read(myWidgetsProvider.notifier);

      notifier.moveBy(0, -1);
      expect(container.read(myWidgetsProvider), ['a', 'b', 'c']);
      notifier.moveBy(0, 1);
      expect(container.read(myWidgetsProvider), ['b', 'a', 'c']);
      notifier.moveBy(2, 1);
      expect(container.read(myWidgetsProvider), ['b', 'a', 'c']);
      await Future<void>.delayed(Duration.zero);
      expect(storage.myIds, ['b', 'a', 'c']);
    });

    test('duplicates keep distinct identity after reorder', () {
      final storage = _FakeStorage();
      final container = _container(
        storage,
        mine: ['tasks', 'tasks_1_1', 'countdown'],
        configs: {
          'tasks': const WidgetConfig(widgetId: 'tasks', label: 'Tasks'),
          'tasks_1_1': const WidgetConfig(
            widgetId: 'tasks',
            instanceId: 'tasks_1_1',
            label: 'Tasks (copy)',
          ),
        },
      );
      container.read(myWidgetsProvider.notifier).reorder(2, 0);
      expect(container.read(myWidgetsProvider), [
        'countdown',
        'tasks',
        'tasks_1_1',
      ]);
      final configs = container.read(widgetConfigsProvider);
      expect(configs['tasks']!.label, 'Tasks');
      expect(configs['tasks_1_1']!.label, 'Tasks (copy)');
    });
  });

  testWidgets('menu Move down reorders; delete Undo restores position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = _FakeStorage();
    final container = _container(
      storage,
      mine: ['tasks', 'countdown', 'pinned_note'],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MyWidgetsScreen()),
      ),
    );
    await tester.pump();

    // Drag handles are labelled for assistive tech.
    expect(find.byTooltip('Drag to reorder Tasks'), findsOneWidget);

    await tester.tap(find.byTooltip('More for Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move down'));
    await tester.pumpAndSettle();
    expect(container.read(myWidgetsProvider), [
      'countdown',
      'tasks',
      'pinned_note',
    ]);
    await tester.pump();
    expect(storage.myIds, ['countdown', 'tasks', 'pinned_note']);

    // Delete the (now second) Tasks and Undo: it returns to index 1,
    // not to its pre-reorder position.
    await tester.tap(find.byTooltip('Remove Tasks'));
    await tester.pumpAndSettle();
    expect(container.read(myWidgetsProvider), ['countdown', 'pinned_note']);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(container.read(myWidgetsProvider), [
      'countdown',
      'tasks',
      'pinned_note',
    ]);
  });
}
