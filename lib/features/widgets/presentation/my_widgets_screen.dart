import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/depth_button.dart';
import '../domain/widget_catalog.dart';
import 'widget_preview.dart';

class MyWidgetsScreen extends ConsumerWidget {
  const MyWidgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(myWidgetsProvider);
    final configs = ref.watch(widgetConfigsProvider);
    return Scaffold(
      appBar: const AppTopBar(
        title: 'My widgets',
        subtitle: 'Your saved, functional widgets',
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
                return Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Builder(
                            builder: (context) {
                              final config =
                                  configs[id] ??
                                  ref
                                      .read(widgetConfigsProvider.notifier)
                                      .configFor(id);
                              return WidgetPreview(
                                key: ValueKey('face-$id'),
                                design: widgetById(id),
                                config: config,
                                onContentChanged: saveContent(
                                  ref.read(widgetConfigsProvider.notifier).save,
                                  config,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widgetById(id).name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              TextButton(
                                onPressed: () => context.push('/editor/$id'),
                                child: const Text('Edit'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Remove ${widgetById(id).name}',
                                onPressed: () {
                                  final name = widgetById(id).name;
                                  ref
                                      .read(myWidgetsProvider.notifier)
                                      .remove(id);
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text('$name removed'),
                                        action: SnackBarAction(
                                          label: 'Undo',
                                          onPressed: () => ref
                                              .read(myWidgetsProvider.notifier)
                                              .restore(index, id),
                                        ),
                                      ),
                                    );
                                },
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
}
