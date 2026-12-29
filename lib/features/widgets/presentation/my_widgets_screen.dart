import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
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
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Nothing here yet. Open a widget in the gallery, '
                  'customise it, and save it — it will appear here with its settings.',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final id in ids) ...[
                  Card(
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
                                tooltip: 'Remove',
                                onPressed: () => ref
                                    .read(myWidgetsProvider.notifier)
                                    .remove(id),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
    );
  }
}
