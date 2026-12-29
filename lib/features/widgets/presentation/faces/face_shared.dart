import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/local_image.dart';
import '../../../../core/theme/appearance.dart';
import '../../domain/widget_content.dart';

/// Called with the full updated content map whenever the user
/// interacts with a face (ticks a task, flips a toggle, checks in…).
typedef ContentChanged = void Function(ContentMap content);

typedef FaceUpdate = void Function(ContentMap patch);

TextStyle faceStyle(
  Color color,
  double size, [
  FontWeight w = FontWeight.w700,
  List<FontFeature>? features,
]) => TextStyle(
  color: color,
  fontSize: size,
  fontWeight: w,
  height: 1.1,
  fontFeatures: features,
);

Color onColor(Color bg) => readableOn(bg);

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

/// Small rounded label, e.g. the date above the clock.
class FacePill extends StatelessWidget {
  const FacePill(this.text, {super.key, required this.fg, required this.tint});
  final String text;
  final Color fg;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: faceStyle(fg, 12, FontWeight.w800),
    ),
  );
}

/// The scalloped shape around one highlighted value.
ShapeDecoration cookieShape(Color color) => ShapeDecoration(
  color: color,
  shape: const StarBorder(
    points: 9,
    innerRadiusRatio: 0.84,
    pointRounding: 0.5,
    valleyRounding: 0.5,
  ),
);

/// Thick rounded progress line used by several faces.
class FaceBar extends StatelessWidget {
  const FaceBar({
    super.key,
    required this.value,
    required this.color,
    required this.fg,
    this.height = 8,
  });
  final double value;
  final Color color;
  final Color fg;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: height,
      backgroundColor: fg.withValues(alpha: 0.12),
      color: color,
    ),
  );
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

/// Standardised 10sp muted footnote for sample or user-entered values.
class SampleFootnote extends StatelessWidget {
  const SampleFootnote(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: faceStyle(color, 10, FontWeight.w600),
  );
}

/// What a device-fed face shows until the phone can answer: what is
/// missing and, where it can be fixed, one button to fix it.
class ConnectFace extends StatelessWidget {
  const ConnectFace({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.fg,
    required this.accent,
    required this.muted,
    required this.size,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color fg;
  final Color accent;
  final Color muted;
  final String size;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final small = size == '2x2';
    final button = action == null || onAction == null
        ? null
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: onColor(accent),
              elevation: 0,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: const StadiumBorder(),
            ),
            onPressed: onAction,
            child: Text(action!, maxLines: 1, overflow: TextOverflow.ellipsis),
          );
    final badge = Container(
      width: small ? 40 : 52,
      height: small ? 40 : 52,
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(small ? 13 : 17),
      ),
      child: Icon(icon, color: fg, size: small ? 21 : 26),
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(fg, small ? 14 : 17, FontWeight.w800),
        ),
        if (!small || button == null) ...[
          const SizedBox(height: 4),
          Text(
            body,
            maxLines: small ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(muted, 12, FontWeight.w600).copyWith(height: 1.25),
          ),
        ],
      ],
    );
    if (small) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          badge,
          Flexible(child: text),
          ?button,
        ],
      );
    }
    return Row(
      children: [
        badge,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(child: text),
              if (button != null) ...[const SizedBox(height: 10), button],
            ],
          ),
        ),
      ],
    );
  }
}

IconData weatherConditionIcon(String condition, {bool isDay = true}) {
  final c = condition.toLowerCase();
  // No sun after dark.
  if (!isDay && (c.contains('clear') || c.contains('partly'))) {
    return Icons.nights_stay_outlined;
  }
  if (c.contains('thunder') || c.contains('storm')) {
    return Icons.thunderstorm_outlined;
  }
  if (c.contains('rain') || c.contains('drizzle') || c.contains('shower')) {
    return Icons.water_drop_outlined;
  }
  if (c.contains('snow') || c.contains('sleet') || c.contains('ice')) {
    return Icons.ac_unit;
  }
  if (c.contains('fog') || c.contains('mist') || c.contains('haze')) {
    return Icons.foggy;
  }
  if (c.contains('wind') || c.contains('breeze')) {
    return Icons.air;
  }
  if (c.contains('partly') || c.contains('mostly sunny')) {
    return Icons.wb_sunny_outlined;
  }
  if (c.contains('cloud') || c.contains('overcast')) {
    return Icons.wb_cloudy_outlined;
  }
  if (c.contains('clear') || c.contains('sun') || c.contains('hot')) {
    return Icons.wb_sunny;
  }
  if (c.contains('night')) {
    return Icons.nights_stay_outlined;
  }
  return Icons.wb_cloudy_outlined;
}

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

class PhotoBox extends StatelessWidget {
  const PhotoBox({
    super.key,
    required this.url,
    required this.caption,
    required this.gradient,
    this.shape = PhotoShape.rounded,
    this.edgeToEdge = false,
  });

  final String url;
  final String caption;
  final List<Color> gradient;
  final PhotoShape shape;

  /// Fill the card and take its corners instead of rounding again.
  final bool edgeToEdge;

  @override
  Widget build(BuildContext context) {
    final fallbackGrad = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
      ),
    );
    final trimmedUrl = url.trim();
    // Photos saved as links by older versions still load.
    final isNetwork = isValidImageUrl(trimmedUrl);
    final content = Stack(
      fit: StackFit.expand,
      children: [
        if (trimmedUrl.isNotEmpty && isNetwork)
          CachedNetworkImage(
            imageUrl: trimmedUrl,
            fit: BoxFit.cover,
            memCacheWidth: 800,
            placeholder: (_, _) => fallbackGrad,
            errorWidget: (_, _, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
              ),
              child: const Center(
                child: Icon(Icons.broken_image_outlined, color: Colors.white70),
              ),
            ),
          )
        else if (trimmedUrl.isNotEmpty)
          buildLocalImage(trimmedUrl, fallback: fallbackGrad)
        else
          fallbackGrad,
        if (caption.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x88000000)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: shape == PhotoShape.circle
                      ? TextAlign.center
                      : TextAlign.start,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Color(0x88000000), blurRadius: 8)],
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return switch (shape) {
      PhotoShape.circle => Center(
        child: AspectRatio(aspectRatio: 1, child: ClipOval(child: content)),
      ),
      PhotoShape.arch => ClipPath(clipper: _ArchClipper(), child: content),
      PhotoShape.squircle => ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: content,
      ),
      PhotoShape.rounded => ClipRRect(
        borderRadius: BorderRadius.circular(edgeToEdge ? 0 : 18),
        child: content,
      ),
    };
  }
}

class _ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final r = size.width / 2;
    return Path()
      ..moveTo(0, size.height)
      ..lineTo(0, r.clamp(0, size.height))
      ..arcToPoint(
        Offset(size.width, r.clamp(0, size.height)),
        radius: Radius.circular(r),
      )
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.fraction,
    required this.color,
    required this.track,
    required this.label,
    required this.fg,
    this.labelSize = 18,
    this.size = 86,
    this.icon,
  });

  final double fraction;
  final Color color;
  final Color track;
  final String label;
  final Color fg;
  final double labelSize;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: RingPainter(fraction, color, track),
        child: Center(
          child: icon != null
              ? Icon(icon, color: fg, size: size * 0.42)
              : Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontSize: labelSize,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  RingPainter(this.fraction, this.color, this.track);
  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width < 60 ? 6 : 10
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    canvas.drawArc(
      rect.deflate(6),
      0,
      math.pi * 2,
      false,
      stroke..color = track,
    );
    canvas.drawArc(
      rect.deflate(6),
      -math.pi / 2,
      math.pi * 2 * fraction.clamp(0, 1),
      false,
      stroke..color = color,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}
