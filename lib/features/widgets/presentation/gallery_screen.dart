import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart';
import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/appearance.dart';
import '../../../core/theme/depth_button.dart';
import '../domain/widget_catalog.dart';
import 'chooser_screen.dart';
import 'widget_preview.dart' show saveContent;
import 'widget_tile.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});
  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  /// Every widget comes in 4×2.
  String _size = '4x2';
  WidgetCategory? _filter;
  String _query = '';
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
              d.sizes.contains(_size) &&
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
        subtitle: '${kWidgetCatalog.length} widgets for your home screen',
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
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: scheme.primary,
                            selectedForegroundColor: scheme.onPrimary,
                          ),
                          segments: [
                            for (final size in kWidgetSizes)
                              ButtonSegment(
                                value: size,
                                label: Text(sizeLabel(size)),
                              ),
                          ],
                          selected: {_size},
                          onSelectionChanged: (picked) =>
                              setState(() => _size = picked.single),
                        ),
                      ),
                      const SizedBox(height: 8),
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
                          }),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: pagePadding(context, top: 0),
                  sliver: SliverWidgetTiles(
                    size: _size,
                    itemCount: designs.length,
                    itemBuilder: (context, i) => _tile(context, designs[i]),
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
      selected: _filter == null,
      onSelected: (_) => setState(() => _filter = null),
    ),
    for (final c in WidgetCategory.values)
      ChoiceChip(
        label: Text(c.label),
        selected: _filter == c,
        onSelected: (v) => setState(() => _filter = v ? c : null),
      ),
  ];

  Widget _tile(BuildContext context, WidgetDesign design) {
    final configs = ref.read(widgetConfigsProvider.notifier);
    final config = configs.configFor(design.id);
    return WidgetTile(
      key: ValueKey(design.id),
      design: design,
      config: config,
      size: _size,
      action: 'Add',
      icon: Icons.add,
      onAction: () => context.push(editorPath(design.id, _size)),
      onContentChanged: saveContent(configs.save, config),
    );
  }
}
