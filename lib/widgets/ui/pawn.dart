// lib/widgets/ui/pawn.dart
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// A lacquered wooden pawn, drawn to fill a square box.
class Pawn extends StatelessWidget {
  final Color color;
  final double size;
  const Pawn({super.key, required this.color, required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: PawnPainter(color));
}

class PawnPainter extends CustomPainter {
  final Color color;
  const PawnPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final dark = AppColors.darken(color, .38);
    final light = AppColors.lighten(color, .45);
    Offset p(double x, double y) => Offset(x * s, y * s);

    canvas.drawOval(
        Rect.fromCenter(center: p(.53, .88), width: s * .74, height: s * .22),
        Paint()..color = const Color(0x40000000));

    // Base: a turned foot, seen slightly from above
    canvas.drawOval(
        Rect.fromCenter(center: p(.5, .84), width: s * .68, height: s * .26),
        Paint()..color = dark);
    canvas.drawOval(
        Rect.fromCenter(center: p(.5, .79), width: s * .68, height: s * .24),
        Paint()..color = color);

    final body = Path()
      ..moveTo(s * .27, s * .77)
      ..quadraticBezierTo(s * .43, s * .62, s * .41, s * .40)
      ..lineTo(s * .59, s * .40)
      ..quadraticBezierTo(s * .57, s * .62, s * .73, s * .77)
      ..quadraticBezierTo(s * .5, s * .87, s * .27, s * .77)
      ..close();
    canvas.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(colors: [light, color, dark], stops: const [0, .45, 1])
              .createShader(Rect.fromLTWH(s * .27, s * .4, s * .46, s * .45)));

    // Collar and head
    canvas.drawOval(
        Rect.fromCenter(center: p(.5, .43), width: s * .36, height: s * .12),
        Paint()..color = dark);
    canvas.drawCircle(
        p(.5, .27),
        s * .21,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.4, -.5),
            radius: 1.1,
            colors: [light, color, dark],
            stops: const [0, .45, 1],
          ).createShader(Rect.fromCircle(center: p(.5, .27), radius: s * .21)));
    canvas.drawOval(
        Rect.fromCenter(center: p(.42, .18), width: s * .12, height: s * .08),
        Paint()..color = const Color(0xCCFFFFFF));
  }

  @override
  bool shouldRepaint(PawnPainter old) => old.color != color;
}
