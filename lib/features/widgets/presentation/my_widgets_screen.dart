import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart';
import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/depth_button.dart';
import '../../native_widgets/add_to_home_screen.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import 'widget_preview.dart';

class MyWidgetsScreen extends ConsumerStatefulWidget {
  const MyWidgetsScreen({super.key});

  @override
  ConsumerState<MyWidgetsScreen> createState() => _MyWidgetsScreenState();
}

class _MyWidgetsScreenState extends ConsumerState<MyWidgetsScreen> {
  bool _compact = false;

  @override
  Widget build(BuildContext context) {
    final ids = ref.watch(myWidgetsProvider);
    ref.watch(widgetConfigsProvider);
    ref.watch(appearanceProvider);
    return Scaffold(
      appBar: AppTopBar(
        title: 'My widgets',
        subtitle: ids.length > 1
            ? 'Your saved widgets · drag to reorder'
            : 'Your saved widgets',
        actions: [
          if (ids.isNotEmpty)
            IconButton(
              icon: Icon(
                _compact
                    ? Icons.view_agenda_outlined
                    : Icons.view_list_outlined,
              ),
              tooltip: _compact ? 'Full view' : 'Compact view',
              onPressed: () => setState(() => _compact = !_compact),
            ),
        ],
      ),
      body: ids.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.widgets_outlined,
                      size: 44,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Nothing here yet. Open a widget in the gallery, '
                      'customise it and add it. It is kept here with '
                      'its settings.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    DepthButton(
                      label: 'Browse widgets',
                      icon: Icons.grid_view,
                      onPressed: () => context.go('/'),
                    ),
                  ],
                ),
              ),
            )
          : ReorderableListView.builder(
              padding: pagePadding(context, top: 16),
              itemCount: ids.length,
              buildDefaultDragHandles: false,
              onReorderItem: (oldIndex, newIndex) => ref
                  .read(myWidgetsProvider.notifier)
                  .reorder(oldIndex, newIndex),
              proxyDecorator: (child, index, animation) => Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(28),
                color: Colors.transparent,
                child: child,
              ),
              itemBuilder: (context, index) {
                final id = ids[index];
                final config = ref
                    .read(widgetConfigsProvider.notifier)
                    .configFor(id);
                final design = widgetById(config.widgetId);
                final displayTitle = config.label ?? design.name;
                return Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.only(bottom: 14),
                  // Long-press anywhere on the card drags it; the handle
                  // in the action row drags immediately (mouse/touch).
                  child: ReorderableDelayedDragStartListener(
                    index: index,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: _compact
                            ? Row(
                                children: [
                                  Icon(
                                    design.icon,
                                    color: Color(config.accentArgb),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayTitle,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(
                                          '${sizeLabel(config.size)} · ${config.mode.label}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  _dragHandle(index, displayTitle),
                                  if (!kIsWeb)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_to_home_screen,
                                      ),
                                      tooltip:
                                          'Add $displayTitle to home screen',
                                      onPressed: () =>
                                          addToHomeScreen(context, config),
                                    ),
                                  TextButton(
                                    onPressed: () =>
                                        context.push('/editor/$id'),
                                    child: const Text('Edit'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    tooltip: 'Remove $displayTitle',
                                    onPressed: () =>
                                        _remove(context, index, id),
                                  ),
                                  _moreMenu(
                                    context,
                                    index,
                                    id,
                                    config,
                                    displayTitle,
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  WidgetPreview(
                                    key: ValueKey('face-$id'),
                                    design: design,
                                    config: config,
                                    onContentChanged: saveContent(
                                      ref
                                          .read(widgetConfigsProvider.notifier)
                                          .save,
                                      config,
                                    ),
                                  ),
                                  if (!kIsWeb) ...[
                                    const SizedBox(height: 12),
                                    DepthButton(
                                      label: 'Add to home screen',
                                      icon: Icons.add_to_home_screen,
                                      expand: true,
                                      onPressed: () =>
                                          addToHomeScreen(context, config),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayTitle,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium,
                                            ),
                                            if (config.label != null)
                                              Text(
                                                design.name,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      _dragHandle(index, displayTitle),
                                      TextButton(
                                        onPressed: () =>
                                            context.push('/editor/$id'),
                                        child: const Text('Edit'),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline),
                                        tooltip: 'Remove $displayTitle',
                                        onPressed: () =>
                                            _remove(context, index, id),
                                      ),
                                      _moreMenu(
                                        context,
                                        index,
                                        id,
                                        config,
                                        displayTitle,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  /// Immediate drag handle (48dp target). Long-pressing the card also
  /// drags; the menu's Move up/down covers keyboard and switch users.
  Widget _dragHandle(int index, String title) => Semantics(
    label: 'Drag to reorder $title',
    child: Tooltip(
      message: 'Drag to reorder $title',
      child: ReorderableDragStartListener(
        index: index,
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(Icons.drag_handle),
        ),
      ),
    ),
  );

  Widget _moreMenu(
    BuildContext context,
    int index,
    String id,
    WidgetConfig config,
    String title,
  ) => PopupMenuButton<VoidCallback>(
    tooltip: 'More for $title',
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      PopupMenuItem(
        enabled: index > 0,
        value: () => ref.read(myWidgetsProvider.notifier).moveBy(index, -1),
        child: const ListTile(
          leading: Icon(Icons.arrow_upward),
          title: Text('Move up'),
        ),
      ),
      PopupMenuItem(
        enabled: index < ref.read(myWidgetsProvider).length - 1,
        value: () => ref.read(myWidgetsProvider.notifier).moveBy(index, 1),
        child: const ListTile(
          leading: Icon(Icons.arrow_downward),
          title: Text('Move down'),
        ),
      ),
      PopupMenuItem(
        value: () => _duplicate(index, config, title),
        child: const ListTile(
          leading: Icon(Icons.copy_all_outlined),
          title: Text('Duplicate'),
        ),
      ),
      PopupMenuItem(
        value: () => _reset(config, title),
        child: const ListTile(
          leading: Icon(Icons.restart_alt),
          title: Text('Reset to defaults'),
        ),
      ),
    ],
  );

  void _duplicate(int index, WidgetConfig config, String title) {
    // "Tasks (copy)" duplicates to "Tasks (copy)", not "(copy) (copy)".
    final base = title.replaceFirst(RegExp(r'( \(copy\))+$'), '');
    final copy = ref
        .read(widgetConfigsProvider.notifier)
        .duplicate(config, label: '$base (copy)');
    // Next to the original, where the user is looking.
    ref.read(myWidgetsProvider.notifier).restore(index + 1, copy.instanceId);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Duplicated $title')));
  }

  void _reset(WidgetConfig config, String title) {
    final configs = ref.read(widgetConfigsProvider.notifier);
    configs.save(
      WidgetConfig(
        widgetId: config.widgetId,
        instanceId: config.instanceId,
        label: config.label,
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text('$title reset to defaults'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => configs.save(config),
          ),
        ),
      );
  }

  void _remove(BuildContext context, int index, String id) {
    final configs = ref.read(widgetConfigsProvider);
    final config = configs[id];
    final name = config?.label ?? widgetById(config?.widgetId ?? id).name;
    ref.read(myWidgetsProvider.notifier).remove(id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text('$name removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () =>
                ref.read(myWidgetsProvider.notifier).restore(index, id),
          ),
        ),
      );
  }
}
