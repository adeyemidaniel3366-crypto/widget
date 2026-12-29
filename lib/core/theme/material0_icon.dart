import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The Material 0 app icon, drawn in-app so onboarding and About show
/// exactly the launcher artwork: dark ink rounded square with a subtle
/// diagonal gradient, a bold cream "0" oval ring, an amber arc over
/// the top-right of the ring, an amber dot further round it and a
/// small teal expressive dot. Geometry matches the adaptive icon
/// (108-unit design space) and web/favicon.svg.
class Material0Icon extends StatelessWidget {
  const Material0Icon({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Material 0 icon',
      child: SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _Material0IconPainter()),
      ),
    );
  }
}

class _Material0IconPainter extends CustomPainter {
  const _Material0IconPainter();

  static const _ink = Color(0xFF101114);
  static const _inkLight = Color(0xFF1E2126);
  static const _cream = Color(0xFFF4F1EA);
  static const _amber = Color(0xFFF0A202);
  static const _teal = Color(0xFF35B5A6);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw in the icon's 108-unit design space, scaled to [size].
    final s = size.shortestSide / 108;
    Offset at(double x, double y) => Offset(x * s, y * s);

    // Rounded-square background with the diagonal ink gradient.
    final bounds = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(24 * s)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_inkLight, _ink],
        ).createShader(bounds),
    );

    // Cream "0" ring: centre (54, 54), radii 21 x 27, stroke 10.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10 * s
      ..color = _cream;
    canvas.drawOval(
      Rect.fromCenter(center: at(54, 54), width: 42 * s, height: 54 * s),
      ringPaint,
    );

    // Amber arc over the top-right of the ring, -78deg to -14deg
    // (parametric ellipse points, y down), with round caps.
    Offset onRing(double degrees) {
      final t = degrees * math.pi / 180;
      return at(54 + 21 * math.cos(t), 54 + 27 * math.sin(t));
    }

    final arc = Path()..moveTo(onRing(-78).dx, onRing(-78).dy);
    for (var deg = -76; deg <= -14; deg += 2) {
      final p = onRing(deg.toDouble());
      arc.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      arc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * s
        ..strokeCap = StrokeCap.round
        ..color = _amber,
    );

    // Amber dot at 10deg and the small teal dot at 155deg, on the ring.
    canvas.drawCircle(onRing(10), 4.2 * s, Paint()..color = _amber);
    canvas.drawCircle(onRing(155), 3 * s, Paint()..color = _teal);
  }

  @override
  bool shouldRepaint(_Material0IconPainter oldDelegate) => false;
}
