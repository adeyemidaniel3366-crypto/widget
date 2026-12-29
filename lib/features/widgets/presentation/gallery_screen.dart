import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/depth_button.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import 'widget_preview.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});
  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  WidgetCategory? _filter;
  bool _nativeOnly = false;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final configs = ref.watch(widgetConfigsProvider);
    final scheme = Theme.of(context).colorScheme;
    final designs = kWidgetCatalog
        .where(
          (d) =>
              (!_nativeOnly || d.nativeReady) &&
              (_filter == null || d.category == _filter) &&
              (_query.isEmpty ||
                  d.name.toLowerCase().contains(_query.toLowerCase()) ||
                  d.tagline.toLowerCase().contains(_query.toLowerCase()) ||
                  d.category.label.toLowerCase().contains(
                    _query.toLowerCase(),
                  )),
        )
        .toList();
    return Scaffold(
      appBar: const AppTopBar(
        title: 'Material 0',
        subtitle: '22 expressive widgets — tap a face, it works',
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context)
              .scale(1)
              .clamp(1.0, 1.6);
          // Two columns once there is room and text scale isn't huge;
          // one column on phones or large accessibility text sizes.
          final columns = (constraints.maxWidth >= 640 && scale <= 1.35)
              ? 2
              : 1;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kIsWeb
                            ? 'Each card is the home-screen face. Customise it here — '
                                  'pinning works in the Android app. Battery Ring and Pinned Note are live.'
                            : 'Each card is the home-screen face. Customise it, then pin it. '
                                  'Battery Ring and Pinned Note are live; the rest preview until their native phase.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      SearchBar(
                        controller: _searchController,
                        hintText: 'Search widgets',
                        leading: const Icon(Icons.search),
                        trailing: _query.isEmpty
                            ? null
                            : [
                                IconButton(
                                  icon: const Icon(Icons.clear),
                                  tooltip: 'Clear search',
                                  onPressed: () => setState(() {
                                    _query = '';
                                    _searchController.clear();
                                  }),
                                ),
                              ],
                        elevation: const WidgetStatePropertyAll(0.0),
                        backgroundColor: WidgetStatePropertyAll(
                          scheme.surfaceContainerHigh,
                        ),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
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
                              tone: (!_nativeOnly && _filter == null)
                                  ? DepthTone.accent
                                  : DepthTone.raised,
                              onPressed: () => setState(() {
                                _nativeOnly = false;
                                _filter = null;
                              }),
                            ),
                            const SizedBox(width: 8),
                            DepthButton(
                              label:
                                  'Pins live (${kWidgetCatalog.where((w) => w.nativeReady).length})',
                              compact: true,
                              tone: _nativeOnly
                                  ? DepthTone.accent
                                  : DepthTone.raised,
                              onPressed: () =>
                                  setState(() => _nativeOnly = !_nativeOnly),
                            ),
                            for (final c in WidgetCategory.values) ...[
                              const SizedBox(width: 8),
                              DepthButton(
                                label: c.label,
                                compact: true,
                                tone: _filter == c
                                    ? DepthTone.accent
                                    : DepthTone.raised,
                                onPressed: () => setState(
                                  () => _filter = _filter == c ? null : c,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              if (designs.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 40,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        const Text('No widgets match that search.'),
                        const SizedBox(height: 12),
                        DepthButton(
                          label: 'Clear search and filters',
                          compact: true,
                          onPressed: () => setState(() {
                            _query = '';
                            _searchController.clear();
                            _filter = null;
                            _nativeOnly = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: columns == 1
                      ? SliverList.builder(
                          itemCount: designs.length,
                          itemBuilder: (context, i) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _tile(context, designs[i], configs),
                          ),
                        )
                      : SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                mainAxisExtent: 340 + (60 * scale),
                              ),
                          itemCount: designs.length,
                          itemBuilder: (context, i) =>
                              _tile(context, designs[i], configs),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    WidgetDesign design,
    Map<String, WidgetConfig> configs,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final config =
        configs[design.id] ??
        ref.read(widgetConfigsProvider.notifier).configFor(design.id);
    return RepaintBoundary(
      key: ValueKey(design.id),
      child: _GalleryTile(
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
                child: WidgetPreview(
                  key: ValueKey('face-${design.id}'),
                  design: design,
                  config: config,
                  onContentChanged: saveContent(
                    ref.read(widgetConfigsProvider.notifier).save,
                    config,
                  ),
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
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                design.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (design.nativeReady) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'Pins live',
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${design.tagline} · ${design.sizes.join(' · ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  DepthButton(
                    label: design.nativeReady ? 'Pin…' : 'Edit',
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
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.child});
  final Widget child;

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
      // No card-level tap: faces contain their own controls, and
      // nesting them inside a card InkWell confuses taps, focus
      // order and semantics. The footer button opens the editor.
      child: child,
    );
  }
}
