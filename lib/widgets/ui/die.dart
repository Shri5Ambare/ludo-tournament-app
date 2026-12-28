// lib/widgets/ui/die.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/collection.dart';
import '../../providers/settings_provider.dart';
import 'weave.dart';

/// A real cube: it tumbles while [rolling] and comes to rest showing [value].
class Die extends ConsumerStatefulWidget {
  final int value; // 0 shows a one, for a die that hasn't been thrown
  final bool rolling;
  final double size;
  final double pace; // shortens the tumble when bots play fast
  final DieStyle? style; // the player's chosen die unless given
  const Die(
      {super.key, required this.value, this.rolling = false, this.size = 56, this.pace = 1, this.style});

  @override
  ConsumerState<Die> createState() => _DieState();
}

class _DieState extends ConsumerState<Die> with SingleTickerProviderStateMixin {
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
  Widget build(BuildContext context) {
    final style = widget.style ??
        ref.watch(settingsProvider.select((s) => s.onTable(CollectionKind.die))) as DieStyle;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size.square(widget.size),
        painter: _DiePainter(widget.value.clamp(1, 6), _c.value, style),
      ),
    );
  }
}

class _DiePainter extends CustomPainter {
  final int value;
  final double t;
  final DieStyle style;
  _DiePainter(this.value, this.t, this.style);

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
    final face = Color.lerp(style.shade, style.face, facing)!;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(edge * .06)),
        Paint()..color = AppColors.darken(face, .12));
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(edge * .02), Radius.circular(edge * .18)),
        Paint()..color = face);
    _paintTexture(canvas, rect.deflate(edge * .02), edge, face);
    // The one is marked in its own colour, as on carved dice
    final ink = Paint()..color = pips == 1 ? style.one : style.pip;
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

  void _paintTexture(Canvas canvas, Rect rect, double edge, Color face) {
    if (style.texture == DieTexture.plain) return;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(edge * .18)));
    Paint vein(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = edge * width;
    Offset p(double x, double y) => rect.topLeft + Offset(x * rect.width, y * rect.height);
    void curve(Offset a, Offset b, Offset c, Paint paint) => canvas.drawPath(
        Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(b.dx, b.dy, c.dx, c.dy), paint);
    switch (style.texture) {
      case DieTexture.plain:
        break;
      case DieTexture.wood:
        final grain = vein(AppColors.darken(face, .16), .025);
        for (var i = 0; i < 7; i++) {
          final y = .06 + i * .15;
          curve(p(0, y), p(.5, y + (i.isEven ? .1 : -.06)), p(1, y + .02), grain);
        }
      case DieTexture.stone:
        curve(p(-.1, .3), p(.5, .1), p(1.1, .62), vein(AppColors.darken(face, .14), .03));
        curve(p(.3, -.1), p(.35, .6), p(.8, 1.1), vein(AppColors.darken(face, .1), .02));
        curve(p(-.1, .8), p(.3, .62), p(.55, 1.1), vein(AppColors.lighten(face, .5), .03));
      case DieTexture.woven:
        final band = rect.height * .115;
        for (var side = 0; side < 4; side++) {
          canvas.save();
          canvas.rotate(side * pi / 2);
          final strip = Rect.fromLTWH(rect.left, rect.top, rect.width, band);
          canvas.drawRect(strip, Paint()..color = const Color(0xFF8E1730));
          Weave.paint(canvas, strip, const [Color(0xFFFFA42B), Color(0xFFFBFAF5), Color(0xFF11292D)]);
          canvas.restore();
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DiePainter old) =>
      old.value != value || old.t != t || old.style != style;
}
