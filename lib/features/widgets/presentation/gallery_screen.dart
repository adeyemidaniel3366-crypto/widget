import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../domain/widget_catalog.dart';
import 'widget_preview.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});
  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  WidgetCategory? _filter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final configs = ref.watch(widgetConfigsProvider);
    final designs = kWidgetCatalog
        .where(
          (d) =>
              (_filter == null || d.category == _filter) &&
              d.name.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Widgets')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '22 expressive widgets',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            kIsWeb
                ? 'Web preview: customise any design here — pinning to a '
                      'home screen works in the Android app. Battery Ring is '
                      'live first; the rest are previews until their native phase.'
                : 'Customise a design, then pin it to your home screen. '
                      'Battery Ring is live first; the rest are previews until their native phase.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          SearchBar(
            hintText: 'Search widgets',
            leading: const Icon(Icons.search),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final c in WidgetCategory.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: _filter == c,
                  onSelected: (_) => setState(() => _filter = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (designs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No widgets match that search.'),
            ),
          for (final design in designs) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/editor/${design.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WidgetPreview(
                        design: design,
                        config:
                            configs[design.id] ??
                            ref
                                .read(widgetConfigsProvider.notifier)
                                .configFor(design.id),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              design.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (design.nativeReady)
                            const Chip(
                              label: Text('Ready to pin'),
                              avatar: Icon(Icons.push_pin, size: 16),
                            )
                          else
                            const Chip(label: Text('Preview')),
                        ],
                      ),
                      Text(
                        '${design.tagline} · ${design.sizes.join(' · ')} · ${design.permissions}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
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
