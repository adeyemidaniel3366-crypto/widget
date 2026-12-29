import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/depth_button.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final designs = kWidgetCatalog
        .where(
          (d) =>
              (_filter == null || d.category == _filter) &&
              d.name.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: const AppTopBar(
        title: 'Widgets',
        subtitle: '22 expressive widgets — tap a face, it works',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            kIsWeb
                ? 'Each card is the home-screen face. Customise it here — '
                      'pinning works in the Android app. Battery Ring is live.'
                : 'Each card is the home-screen face. Customise it, then pin it. '
                      'Battery Ring is live; the rest preview until their native phase.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          SearchBar(
            hintText: 'Search widgets',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0.0),
            backgroundColor: WidgetStatePropertyAll(
              scheme.surfaceContainerHigh,
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                DepthButton(
                  label: 'All',
                  compact: true,
                  tone: _filter == null ? DepthTone.accent : DepthTone.raised,
                  onPressed: () => setState(() => _filter = null),
                ),
                for (final c in WidgetCategory.values) ...[
                  const SizedBox(width: 8),
                  DepthButton(
                    label: c.label,
                    compact: true,
                    tone: _filter == c ? DepthTone.accent : DepthTone.raised,
                    onPressed: () => setState(() => _filter = c),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (designs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No widgets match that search.'),
            ),
          for (final design in designs) ...[
            _GalleryTile(
              onOpen: () => context.push('/editor/${design.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: scheme.brightness == Brightness.dark
                            ? const [Color(0xFF24211C), Color(0xFF14181A)]
                            : const [Color(0xFFE7D7BE), Color(0xFFD5E2DC)],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                      child: Builder(
                        builder: (context) {
                          final config =
                              configs[design.id] ??
                              ref
                                  .read(widgetConfigsProvider.notifier)
                                  .configFor(design.id);
                          return WidgetPreview(
                            design: design,
                            config: config,
                            onContentChanged: saveContent(
                              ref.read(widgetConfigsProvider.notifier).save,
                              config,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                design.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${design.tagline} · ${design.sizes.join(' · ')}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DepthButton(
                          label: design.nativeReady ? 'Pin' : 'Preview',
                          icon: design.nativeReady
                              ? Icons.push_pin
                              : Icons.visibility_outlined,
                          compact: true,
                          tone: design.nativeReady
                              ? DepthTone.accent
                              : DepthTone.raised,
                          onPressed: () => context.push('/editor/${design.id}'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.child, required this.onOpen});
  final Widget child;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onOpen, child: child),
    );
  }
}
