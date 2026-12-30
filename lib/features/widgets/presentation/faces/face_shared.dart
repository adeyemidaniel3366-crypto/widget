import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/local_image.dart';
import '../../../../core/theme/appearance.dart';
import '../../domain/widget_content.dart';

// The parts every preview is made of. They copy CatalogWidget.kt, which
// draws the same widgets on the home screen: change both together.
// preview_match_test.dart compares the two.

/// Called with the full updated content map whenever the user
/// interacts with a face (ticks a task, checks in…).
typedef ContentChanged = void Function(ContentMap content);

typedef FaceUpdate = void Function(ContentMap patch);

/// Room each size has on a home screen, in dp. The home-screen tests
/// draw the widgets at the same sizes.
Size homeScreenSize(String size) => switch (size) {
  '2x2' => const Size(168, 168),
  '4x4' => const Size(352, 352),
  '4x1' => const Size(352, 64),
  _ => const Size(352, 168),
};

/// What one face is drawn from: its content, colours and room.
class Face {
  const Face({
    required this.content,
    required this.fg,
    required this.accent,
    required this.size,
  });

  final ContentMap content;
  final Color fg;
  final Color accent;
  final String size;

  bool get wide => size != '2x2';
  bool get tall => size == '4x4';
  Color get muted => fg.withValues(alpha: 0.72);

  /// Faint panel or track behind something.
  Color get tint => fg.withValues(alpha: 0.1);

  /// Text and ticks drawn on the accent colour.
  Color get onAccent => readableOn(accent);
  Color get ink => accentInk(accent, fg);
}

/// [accent] as text: darkened on light cards until it is readable, so
/// amber on white is not a faint smudge. [fg] says which kind it is.
Color accentInk(Color accent, Color fg) {
  if (fg.computeLuminance() > 0.5) return accent;
  var ink = accent;
  for (var i = 0; i < 12 && 1.05 / (ink.computeLuminance() + 0.05) < 4.6; i++) {
    ink = Color.lerp(ink, Colors.black, 0.12)!;
  }
  return ink;
}

/// One text of a widget.
class Line extends StatelessWidget {
  const Line(
    this.text,
    this.color,
    this.size, {
    super.key,
    this.weight = FontWeight.w700,
    this.maxLines = 1,
    this.align,
    this.clock = false,
    this.italic = false,
    this.struck = false,
    this.family,
  });

  final String text;
  final Color color;
  final double size;
  final FontWeight weight;
  final int maxLines;
  final TextAlign? align;

  /// Clocks sit tight; other Android text has a little air around it.
  final bool clock;
  final bool italic;
  final bool struck;
  final String? family;

  @override
  Widget build(BuildContext context) {
    final line = Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: weight,
        fontStyle: italic ? FontStyle.italic : null,
        fontFamily: family,
        decoration: struck ? TextDecoration.lineThrough : null,
        decorationColor: color,
      ),
    );
    if (clock) return line;
    final sp = MediaQuery.textScalerOf(context).scale(size);
    return Padding(
      padding: EdgeInsets.only(top: sp * 0.128, bottom: sp * 0.027),
      child: line,
    );
  }
}

/// Text as large as its space allows.
class FillText extends StatelessWidget {
  const FillText(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: FittedBox(
      child: Text(
        text,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: color,
          fontSize: 100,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

/// Fills the card. Like Android, cuts off what does not fit, which only
/// happens with very large system text.
class Fill extends StatelessWidget {
  const Fill({
    super.key,
    this.alignment = Alignment.centerLeft,
    required this.child,
  });
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: OverflowBox(
      alignment: alignment,
      minHeight: 0,
      maxHeight: double.infinity,
      child: child,
    ),
  );
}

/// [Fill] with things under each other, starting at the left.
class FillColumn extends StatelessWidget {
  const FillColumn({
    super.key,
    this.alignment = Alignment.centerLeft,
    this.centred = false,
    required this.children,
  });
  final Alignment alignment;
  final bool centred;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Fill(
    alignment: alignment,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centred
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: children,
    ),
  );
}

/// A part of a widget that does something when tapped.
class Tappable extends StatelessWidget {
  const Tappable({super.key, required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: child,
          ),
        );
}

/// A round button that is big enough to hit.
class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon,
    this.label,
    this.f, {
    super.key,
    required this.onTap,
    this.filled = false,
    this.size = 44,
  });
  final IconData icon;
  final String label;
  final Face f;
  final VoidCallback onTap;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: filled ? f.accent : f.tint,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: 24, color: filled ? f.onAccent : f.fg),
        ),
      ),
    ),
  );
}

/// Icon, headline and one line of help: nothing to show yet.
class Prompt extends StatelessWidget {
  const Prompt(
    this.f,
    this.icon,
    this.title,
    this.body, {
    super.key,
    this.onTap,
  });
  final Face f;
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tappable(
    onTap: onTap,
    child: FillColumn(
      children: [
        Icon(icon, size: 28, color: f.accent),
        const SizedBox(height: 8),
        Line(title, f.fg, 15, maxLines: 2),
        const SizedBox(height: 2),
        Line(body, f.muted, 12, weight: FontWeight.w500, maxLines: 2),
      ],
    ),
  );
}

/// Four in a row, or a square of four on a small widget.
class Tiles<T> extends StatelessWidget {
  const Tiles(
    this.f,
    this.all, {
    super.key,
    required this.tile,
    this.below = const [],
  });
  final Face f;
  final List<T> all;
  final Widget Function(T item) tile;
  final List<Widget> below;

  @override
  Widget build(BuildContext context) {
    final across = f.wide ? 4 : 2;
    final shown = all.take(across * (f.tall || !f.wide ? 2 : 1)).toList();
    final rows = (shown.length / across).ceil();
    return FillColumn(
      children: [
        for (var row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = row * across; i < (row + 1) * across; i++)
                  if (i < shown.length)
                    Expanded(
                      child: Center(heightFactor: 1, child: tile(shown[i])),
                    )
                  // A short last row lines up with the one above.
                  else if (rows > 1)
                    const Spacer(),
              ],
            ),
          ),
        ...below,
      ],
    );
  }
}

/// The name under a tile. Small widgets only have room for the icon.
class NamedTile extends StatelessWidget {
  const NamedTile(
    this.f,
    this.name, {
    super.key,
    required this.onTap,
    required this.child,
  });
  final Face f;
  final String name;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: f.wide ? null : name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          child,
          if (f.wide) ...[const SizedBox(height: 4), Line(name, f.fg, 12)],
        ],
      ),
    ),
  );
}

/// Thick rounded progress line.
class FaceBar extends StatelessWidget {
  const FaceBar(this.f, this.value, {super.key});
  final Face f;
  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: SizedBox(
      height: 8,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: f.tint),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: ColoredBox(color: f.accent),
          ),
        ],
      ),
    ),
  );
}

/// Progress ring with something inside.
class Ring extends StatelessWidget {
  const Ring(
    this.f,
    this.fraction,
    this.side, {
    super.key,
    this.stroke = 0.11,
    this.inset = 0.055 + 1 / 240,
    required this.child,
  });
  final Face f;
  final double fraction;
  final double side;

  /// Line width and its distance from the edge, as parts of [side].
  final double stroke;
  final double inset;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: side,
    child: CustomPaint(
      painter: _RingPainter(fraction, f.accent, stroke, inset),
      child: Center(child: child),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color, this.stroke, this.inset);
  final double fraction;
  final Color color;
  final double stroke;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * stroke
      ..strokeCap = StrokeCap.round;
    final box = (Offset.zero & size).deflate(size.width * inset);
    canvas.drawOval(box, line..color = color.withValues(alpha: 0.24));
    if (fraction <= 0) return;
    canvas.drawArc(
      box,
      -math.pi / 2,
      math.pi * 2 * fraction.clamp(0.01, 1),
      false,
      line..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color;
}

const dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const dayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const monthLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
String monthShort(DateTime d) => monthLong[d.month - 1].substring(0, 3);

/// Expressive crop shapes for Photo Frame and Photo Slideshow.
enum PhotoShape {
  rounded('Rounded'),
  squircle('Squircle'),
  arch('Arch'),
  circle('Circle');

  const PhotoShape(this.label);
  final String label;

  static PhotoShape fromName(String name) => PhotoShape.values.firstWhere(
    (e) => e.name == name,
    orElse: () => PhotoShape.rounded,
  );
}

/// A chosen photo, filling its box. Older versions could save a link.
Widget photoImage(String url) {
  const blank = ColoredBox(color: Color(0xFF3A3834));
  return isValidImageUrl(url)
      ? CachedNetworkImage(
          imageUrl: url.trim(),
          fit: BoxFit.cover,
          memCacheWidth: 800,
          placeholder: (_, _) => blank,
          errorWidget: (_, _, _) => blank,
        )
      : buildLocalImage(url.trim(), fallback: blank);
}
