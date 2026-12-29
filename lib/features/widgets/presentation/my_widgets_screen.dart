import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/depth_button.dart';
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
    final configs = ref.watch(widgetConfigsProvider);
    return Scaffold(
      appBar: AppTopBar(
        title: 'My widgets',
        subtitle: 'Your saved, functional widgets',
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
                      'customise it, and save it — it will appear here '
                      'with its settings.',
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
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: ids.length,
              itemBuilder: (context, index) {
                final id = ids[index];
                final config =
                    configs[id] ??
                    ref.read(widgetConfigsProvider.notifier).configFor(id);
                final design = widgetById(config.widgetId);
                final displayTitle = config.label ?? design.name;
                return Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.only(bottom: 14),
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
                                        '${config.size} · ${config.mode.label}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.push('/editor/$id'),
                                  child: const Text('Edit'),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'Remove $displayTitle',
                                  onPressed: () => _remove(context, index, id),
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
                                    IconButton(
                                      icon: const Icon(Icons.copy_all_outlined),
                                      tooltip: 'Duplicate $displayTitle',
                                      onPressed: () {
                                        final copy = ref
                                            .read(
                                              widgetConfigsProvider.notifier,
                                            )
                                            .duplicate(
                                              config,
                                              label: '$displayTitle (copy)',
                                            );
                                        ref
                                            .read(myWidgetsProvider.notifier)
                                            .add(copy.instanceId);
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Duplicated $displayTitle',
                                              ),
                                            ),
                                          );
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.restart_alt),
                                      tooltip: 'Reset $displayTitle',
                                      onPressed: () {
                                        ref
                                            .read(
                                              widgetConfigsProvider.notifier,
                                            )
                                            .save(
                                              WidgetConfig(
                                                widgetId: config.widgetId,
                                                instanceId: config.instanceId,
                                              ),
                                            );
                                        ScaffoldMessenger.of(context)
                                          ..hideCurrentSnackBar()
                                          ..showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '$displayTitle reset to defaults',
                                              ),
                                            ),
                                          );
                                      },
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          context.push('/editor/$id'),
                                      child: const Text('Edit'),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline),
                                      tooltip: 'Remove ${design.name}',
                                      onPressed: () =>
                                          _remove(context, index, id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                    ),
                  ),
                );
              },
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
