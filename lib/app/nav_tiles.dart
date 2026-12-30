import 'dart:ui';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/appearance.dart';

class NavTileItem {
  const NavTileItem(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Bottom navigation as separate floating tiles: charcoal rounded
/// squares with a glyph each and no bar behind them. The current tab
/// takes the accent colour and a filled glyph.
class NavTiles extends StatelessWidget {
  const NavTiles({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<NavTileItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  static const double tileSize = 58;
  static const double gap = 9;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: gap,
        children: [
          for (var i = 0; i < items.length; i++)
            _Tile(
              item: items[i],
              selected: i == selected,
              onTap: () => onSelected(i),
            ),
        ],
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.item,
    required this.selected,
    required this.onTap,
  });
  final NavTileItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final frosted = isFrosted(context);
    final radius = BorderRadius.circular(18);
    final charcoal = const Color(0xFF262621)
        .withValues(alpha: frosted ? 0.8 : 1);
    final fill = selected ? accent : charcoal;
    final still = MediaQuery.disableAnimationsOf(context);

    Widget tile = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: still ? Duration.zero : const Duration(milliseconds: 180),
          width: NavTiles.tileSize,
          height: NavTiles.tileSize,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            // Keeps a tile's edge visible on a page of the same colour.
            border: Border.all(color: const Color(0x24FFFFFF)),
          ),
          child: Icon(
            selected ? item.selectedIcon : item.icon,
            size: 27,
            color: selected ? readableOn(accent) : Colors.white,
          ),
        ),
      ),
    );
    if (frosted && !selected) {
      tile = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: tile,
        ),
      );
    }
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: item.label,
      child: Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: frosted
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x47000000),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ],
          ),
          child: tile,
        ),
      ),
    );
  }
}

/// A context above the tabs, for sheets: opened from inside a tab they
/// would slide up underneath the navigation tiles.
BuildContext aboveTabs(BuildContext context) =>
    GoRouter.maybeOf(context)?.routerDelegate.navigatorKey.currentContext ??
    context;

/// List padding for a page: [bottom] plus whatever floats over it.
EdgeInsets pagePadding(
  BuildContext context, {
  double top = 8,
  double bottom = 24,
}) => EdgeInsets.fromLTRB(
  16,
  top,
  16,
  bottom + MediaQuery.paddingOf(context).bottom,
);

/// A calm painted wallpaper for places without a real one: broad soft
/// pools of colour for translucent panels to sit on.
class SampleWallpaperPainter extends CustomPainter {
  const SampleWallpaperPainter(this.accent);
  final Color accent;

  /// The lightest thing painted, which text has to stay readable on.
  Color get brightest => Color.lerp(accent, const Color(0xFF7A3B2E), 0.45)!;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF1B2A33));
    void pool(Alignment at, double radius, Color color) => canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: at,
          radius: radius,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(rect),
    );
    pool(const Alignment(-0.9, -0.8), 1.1, const Color(0xFF2F7F86));
    pool(const Alignment(1, -0.25), 1, brightest);
    pool(const Alignment(-0.6, 0.95), 1.1, const Color(0xFF3B4F8F));
    pool(const Alignment(0.9, 1), 0.8, const Color(0xFF7C4A68));
    // Crisp shapes, so the blur setting has something to soften.
    final unit = size.shortestSide;
    void disc(double x, double y, double radius, Color color) =>
        canvas.drawCircle(
          Offset(size.width * x, size.height * y),
          unit * radius,
          Paint()..color = color,
        );
    disc(0.82, 0.2, 0.24, brightest);
    disc(0.1, 0.46, 0.34, const Color(0xFF24616B));
    disc(0.74, 0.68, 0.42, const Color(0xFF34457C));
    disc(0.2, 0.92, 0.28, const Color(0xFF6B4060));
  }

  @override
  bool shouldRepaint(SampleWallpaperPainter old) => old.accent != accent;
}
