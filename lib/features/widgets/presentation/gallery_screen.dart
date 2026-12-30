import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart';
import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/appearance.dart';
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
  bool _nativeOnly = false;
  String _query = '';
  static final _nativeCount = kWidgetCatalog.where((w) => w.nativeReady).length;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(widgetConfigsProvider);
    ref.watch(appearanceProvider);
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
      appBar: AppTopBar(
        title: 'Material 0',
        subtitle:
            '${kWidgetCatalog.length} widgets · $_nativeCount for your home screen',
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
                          isFrosted(context)
                              ? scheme.surfaceContainerHighest
                              : scheme.surfaceContainerHigh,
                        ),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              // Edge to edge, so chips scroll off the screen rather than
              // being cut at the page margin.
              SliverToBoxAdapter(
                child: columns == 1
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Row(spacing: 8, children: _filterChips()),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _filterChips(),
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
                  padding: pagePadding(context, top: 0),
                  // Rows size to their content; a fixed-height grid left
                  // a large blank area under every card.
                  sliver: SliverList.builder(
                    itemCount: (designs.length / columns).ceil(),
                    itemBuilder: (context, row) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: columns == 1
                          ? _tile(context, designs[row])
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 14,
                              children: [
                                for (var i = row * 2; i < row * 2 + 2; i++)
                                  Expanded(
                                    child: i < designs.length
                                        ? _tile(context, designs[i])
                                        : const SizedBox(),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _filterChips() => [
    ChoiceChip(
      label: const Text('All'),
      selected: !_nativeOnly && _filter == null,
      onSelected: (_) => setState(() {
        _nativeOnly = false;
        _filter = null;
      }),
    ),
    ChoiceChip(
      label: Text('Home screen ($_nativeCount)'),
      selected: _nativeOnly,
      onSelected: (v) => setState(() => _nativeOnly = v),
    ),
    for (final c in WidgetCategory.values)
      ChoiceChip(
        label: Text(c.label),
        selected: _filter == c,
        onSelected: (v) => setState(() => _filter = v ? c : null),
      ),
  ];

  Widget _tile(BuildContext context, WidgetDesign design) {
    final scheme = Theme.of(context).colorScheme;
    final config = ref
        .read(widgetConfigsProvider.notifier)
        .configFor(design.id);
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
                // Translucent: let the wallpaper through instead.
                gradient: isFrosted(context)
                    ? null
                    : LinearGradient(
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
                                  'Home screen',
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          design.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        Text(
                          design.sizes.join('  ·  ').replaceAll('x', '×'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  DepthButton(
                    label: design.nativeReady ? 'Add' : 'Edit',
                    icon: design.nativeReady ? Icons.add : Icons.edit_outlined,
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
