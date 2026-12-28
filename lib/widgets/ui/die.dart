// lib/widgets/ui/die.dart
import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';

/// A real cube: it tumbles while [rolling] and comes to rest showing [value].
class Die extends StatefulWidget {
  final int value; // 0 shows a one, for a die that hasn't been thrown
  final bool rolling;
  final double size;
  final double pace; // shortens the tumble when bots play fast
  const Die(
      {super.key, required this.value, this.rolling = false, this.size = 56, this.pace = 1});

  @override
  State<Die> createState() => _DieState();
}

class _DieState extends State<Die> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Motion.roll, value: 1);

  @override
  void initState() {
    super.initState();
    if (widget.rolling) {
      _c.duration = Motion.roll * widget.pace;
      _c.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(Die old) {
    super.didUpdateWidget(old);
    if (widget.rolling && !old.rolling) {
      _c.duration = Motion.roll * widget.pace;
      _c.forward(from: MediaQuery.disableAnimationsOf(context) ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          size: Size.square(widget.size),
          painter: _DiePainter(widget.value.clamp(1, 6), _c.value),
        ),
      );
}

class _DiePainter extends CustomPainter {
  final int value;
  final double t;
  _DiePainter(this.value, this.t);

  // Rotation that carries each face from the front to its place on the cube
  static final Map<int, Matrix4> _faces = {
    1: Matrix4.identity(),
    6: Matrix4.rotationY(pi),
    3: Matrix4.rotationY(pi / 2),
    4: Matrix4.rotationY(-pi / 2),
    2: Matrix4.rotationX(pi / 2),
    5: Matrix4.rotationX(-pi / 2),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.width * .66;
    final left = 1 - Curves.easeOutCubic.transform(t);
    final lift = sin(pi * min(1, t * 1.25)).abs() * (1 - t) * size.width * .5;
    final centre = size.center(Offset(0, -lift));

    canvas.drawOval(
        Rect.fromCenter(
            center: size.center(Offset(size.width * .04, size.width * .36)),
            width: edge * (1.15 - lift / size.width),
            height: edge * .3),
        Paint()..color = const Color(0x40000000));

    final cube = Matrix4.identity()
      ..setEntry(3, 2, .35 / size.width)
      ..rotateX(.34 + left * pi * 4)
      ..rotateY(-.38 + left * pi * 3)
      ..multiply(Matrix4.inverted(_faces[value]!));

    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    for (final f in _faces.entries) {
      final m = cube.multiplied(f.value)
        ..multiply(Matrix4.translationValues(0, 0, -edge / 2));
      // Negative z faces the viewer
      if (_depth(m) > -edge * .04) continue;
      canvas.save();
      canvas.transform(m.storage);
      _paintFace(canvas, f.key, edge, (-_depth(m) / (edge / 2)).clamp(0.0, 1.0));
      canvas.restore();
    }
    canvas.restore();
  }

  static double _depth(Matrix4 m) => m.entry(2, 3);

  void _paintFace(Canvas canvas, int pips, double edge, double facing) {
    final rect = Rect.fromCenter(center: Offset.zero, width: edge, height: edge);
    final face = Color.lerp(const Color(0xFFB9C4BF), const Color(0xFFFFFEFA), facing)!;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(edge * .06)),
        Paint()..color = AppColors.darken(face, .12));
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(edge * .02), Radius.circular(edge * .18)),
        Paint()..color = face);
    // A single crimson pip marks the one, as on carved dice
    final ink = Paint()..color = pips == 1 ? AppColors.redPlayer : AppColors.ink;
    final g = edge * .27;
    const spots = {
      1: [(0, 0)],
      2: [(-1, -1), (1, 1)],
      3: [(-1, -1), (0, 0), (1, 1)],
      4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
      5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
      6: [(-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1)],
    };
    for (final (x, y) in spots[pips]!) {
      canvas.drawCircle(Offset(x * g, y * g), edge * (pips == 1 ? .14 : .095), ink);
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) => old.value != value || old.t != t;
}
