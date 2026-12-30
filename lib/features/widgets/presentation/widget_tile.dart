import 'package:material_ui/material_ui.dart';

import '../../../core/theme/appearance.dart';
import '../../../core/theme/depth_button.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import 'faces/face_shared.dart' show ContentChanged;
import 'widget_preview.dart';

/// A widget in a list: how it looks in [size], what it is, and one
/// button. Small ones are narrow, so two fit side by side.
class WidgetTile extends StatelessWidget {
  const WidgetTile({
    super.key,
    required this.design,
    required this.config,
    required this.size,
    required this.action,
    required this.icon,
    required this.onAction,
    this.onContentChanged,
  });

  final WidgetDesign design;
  final WidgetConfig config;
  final String size;
  final String action;
  final IconData icon;
  final VoidCallback onAction;

  /// Makes the preview live. Without it, tapping the preview is the
  /// same as the button.
  final ContentChanged? onContentChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final small = size == '2x2';
    final title = config.label ?? design.name;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    Widget preview = WidgetPreview(
      key: ValueKey('face-${config.instanceId}'),
      design: design,
      config: config.copyWith(size: size),
      fill: small,
      onContentChanged: onContentChanged,
    );
    if (onContentChanged == null) {
      preview = GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The button below says the same to screen readers.
        excludeFromSemantics: true,
        onTap: onAction,
        child: ExcludeSemantics(child: IgnorePointer(child: preview)),
      );
    }

    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (!small) ...[
          const SizedBox(height: 2),
          Text(
            design.tagline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
          Text(design.sizes.map(sizeLabel).join('  ·  '), style: muted),
        ],
      ],
    );
    final button = DepthButton(
      label: action,
      icon: icon,
      compact: true,
      expand: small,
      onPressed: onAction,
    );

    return RepaintBoundary(
      child: Material(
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
        // order and semantics.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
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
                child: preview,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: small
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [about, button],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Expanded(child: about),
                        button,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tiles in as many columns as fit: small widgets two to a row on a
/// phone, wide ones one. Rows size to their content; a fixed-height grid
/// left a large blank area under every card.
class SliverWidgetTiles extends StatelessWidget {
  const SliverWidgetTiles({
    super.key,
    required this.size,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String size;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      // One column fewer when large text needs the room.
      final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
      final wide = constraints.crossAxisExtent >= 600 && !large;
      final columns = switch (size) {
        '2x2' => wide ? 4 : (large ? 1 : 2),
        _ => wide ? 2 : 1,
      };
      return SliverList.builder(
        itemCount: (itemCount / columns).ceil(),
        itemBuilder: (context, row) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: columns == 1
              ? itemBuilder(context, row)
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    for (var i = row * columns; i < (row + 1) * columns; i++)
                      Expanded(
                        child: i < itemCount
                            ? itemBuilder(context, i)
                            : const SizedBox(),
                      ),
                  ],
                ),
        ),
      );
    },
  );
}
