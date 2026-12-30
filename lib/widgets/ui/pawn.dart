// lib/widgets/ui/pawn.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/collection.dart';
import '../../providers/settings_provider.dart';
import 'weave.dart';

/// One playing piece, drawn to fill a square box. Uses the player's chosen
/// set unless [set] is given.
class Pawn extends ConsumerWidget {
  final Color color;
  final double size;
  final PawnSet? set;
  final bool outlined; // stands out on squares of its own colour
  const Pawn({super.key, required this.color, required this.size, this.set, this.outlined = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CustomPaint(
        size: Size.square(size),
        painter: PawnPainter(
            color,
            set?.shape ??
                (ref.watch(settingsProvider
                        .select((s) => s.onTable(CollectionKind.pawns))) as PawnSet)
                    .shape,
            outlined),
      );
}

/// Every shape stands on the same spot (its foot near 0.85 of the height) and
/// is mostly the player's colour, so sets can be swapped freely.
class PawnPainter extends CustomPainter {
  final Color color;
  final PawnShape shape;
  final bool outlined;
  const PawnPainter(this.color, [this.shape = PawnShape.pawn, this.outlined = false]);

  static const _brass = Color(0xFFE3B448);
  static const _cream = Color(0xFFFFF4D9);

  Color get _dark => AppColors.darken(color, .38);
  Color get _light => AppColors.lighten(color, .45);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width); // draw in a 1x1 box
    _oval(canvas, .53, .88, .74, .22, const Color(0x40000000));
    if (outlined) {
      // The same shape in cloth white, nudged all round, makes an even edge
      canvas.saveLayer(
          const Rect.fromLTRB(-.5, -.5, 1.5, 1.5),
          Paint()
            ..colorFilter =
                const ColorFilter.mode(AppColors.cotton, BlendMode.srcIn));
      for (var i = 0; i < 12; i++) {
        final way = Offset.fromDirection(i * pi / 6, .045);
        canvas.save();
        canvas.translate(way.dx, way.dy);
        _shape(canvas);
        canvas.restore();
      }
      canvas.restore();
    }
    _shape(canvas);
    canvas.restore();
  }

  void _shape(Canvas canvas) {
    switch (shape) {
      case PawnShape.pawn:
        _turnedBody(canvas);
        _ball(canvas, const Offset(.5, .27), .21);
      case PawnShape.king:
        _turnedBody(canvas);
        _crown(canvas);
      case PawnShape.marble:
        _marble(canvas);
      case PawnShape.bell:
        _bell(canvas);
      case PawnShape.lamp:
        _lamp(canvas);
      case PawnShape.cup:
        _cup(canvas);
      case PawnShape.drum:
        _drum(canvas);
      case PawnShape.cap:
        _cap(canvas);
      case PawnShape.kite:
        _kite(canvas);
      case PawnShape.mountain:
        _mountain(canvas);
    }
  }

  void _oval(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          Paint()..color = color);

  /// Light from the left, across [rect].
  Paint _round(Rect rect) => Paint()
    ..shader = LinearGradient(colors: [_light, color, _dark], stops: const [0, .45, 1])
        .createShader(rect);

  Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width;

  void _foot(Canvas c) {
    _oval(c, .5, .84, .68, .26, _dark);
    _oval(c, .5, .79, .68, .24, color);
  }

  void _turnedBody(Canvas c) {
    _foot(c);
    c.drawPath(
        Path()
          ..moveTo(.27, .77)
          ..quadraticBezierTo(.43, .62, .41, .40)
          ..lineTo(.59, .40)
          ..quadraticBezierTo(.57, .62, .73, .77)
          ..quadraticBezierTo(.5, .87, .27, .77)
          ..close(),
        _round(const Rect.fromLTWH(.27, .4, .46, .45)));
    _oval(c, .5, .43, .36, .12, _dark);
  }

  void _ball(Canvas c, Offset at, double r) {
    c.drawCircle(
        at,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.4, -.5),
            radius: 1.1,
            colors: [_light, color, _dark],
            stops: const [0, .45, 1],
          ).createShader(Rect.fromCircle(center: at, radius: r)));
    _oval(c, at.dx - r * .38, at.dy - r * .43, r * .57, r * .38, const Color(0xCCFFFFFF));
  }

  void _crown(Canvas c) {
    final crown = Path()
      ..moveTo(.31, .41)
      ..lineTo(.25, .15)
      ..lineTo(.38, .27)
      ..lineTo(.5, .08)
      ..lineTo(.62, .27)
      ..lineTo(.75, .15)
      ..lineTo(.69, .41)
      ..quadraticBezierTo(.5, .47, .31, .41)
      ..close();
    c.drawPath(crown, Paint()..color = _brass);
    c.drawPath(crown, _line(const Color(0xFF8A5B12), .025));
    for (final p in const [Offset(.25, .14), Offset(.5, .08), Offset(.75, .14)]) {
      c.drawCircle(p, .05, Paint()..color = color);
    }
    _oval(c, .5, .37, .1, .08, color);
  }

  void _marble(Canvas c) {
    const at = Offset(.5, .5);
    _ball(c, at, .37);
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: .35)));
    c.drawPath(
        Path()
          ..moveTo(.18, .68)
          ..cubicTo(.4, .3, .55, .85, .84, .4),
        _line(_cream.withValues(alpha: .85), .09));
    c.drawPath(
        Path()
          ..moveTo(.2, .8)
          ..cubicTo(.45, .5, .6, .95, .86, .56),
        _line(_dark.withValues(alpha: .7), .05));
    c.restore();
    _oval(c, .37, .32, .17, .11, const Color(0xE6FFFFFF));
  }

  void _bell(Canvas c) {
    c.drawCircle(const Offset(.5, .14), .07, _line(_brass, .05));
    c.drawCircle(const Offset(.5, .86), .07, Paint()..color = _brass);
    c.drawPath(
        Path()
          ..moveTo(.14, .8)
          ..quadraticBezierTo(.3, .68, .3, .42)
          ..quadraticBezierTo(.31, .2, .5, .2)
          ..quadraticBezierTo(.69, .2, .7, .42)
          ..quadraticBezierTo(.7, .68, .86, .8)
          ..quadraticBezierTo(.5, .92, .14, .8)
          ..close(),
        _round(const Rect.fromLTWH(.14, .2, .72, .65)));
    c.drawPath(Path()..moveTo(.29, .6)..quadraticBezierTo(.5, .68, .71, .6), _line(_brass, .05));
    c.drawPath(Path()..moveTo(.16, .8)..quadraticBezierTo(.5, .91, .84, .8), _line(_dark, .04));
  }

  void _lamp(Canvas c) {
    // Flame first, rising out of the bowl
    _oval(c, .5, .34, .5, .56, const Color(0x40FFC43D));
    Path flame(double w, double top) => Path()
      ..moveTo(.5, top)
      ..quadraticBezierTo(.5 + w, .42, .5, .6)
      ..quadraticBezierTo(.5 - w, .42, .5, top);
    c.drawPath(flame(.26, .08), Paint()..color = const Color(0xFFFF8A1F));
    c.drawPath(flame(.14, .26), Paint()..color = const Color(0xFFFFE680));
    c.drawPath(
        Path()
          ..moveTo(.1, .6)
          ..quadraticBezierTo(.18, .9, .5, .9)
          ..quadraticBezierTo(.82, .9, .9, .6)
          ..close(),
        _round(const Rect.fromLTWH(.1, .6, .8, .3)));
    _oval(c, .5, .6, .8, .18, _light);
    _oval(c, .5, .61, .64, .11, _dark);
    c.drawPath(flame(.1, .4), Paint()..color = const Color(0xFFFFB52E));
    for (var i = 0; i < 5; i++) {
      c.drawCircle(Offset(.26 + i * .12, .755 + (i - 2).abs() * -.018), .024, Paint()..color = _cream);
    }
  }

  void _cup(Canvas c) {
    final steam = _line(const Color(0xB3FFFFFF), .04);
    c.drawPath(Path()..moveTo(.4, .24)..cubicTo(.33, .17, .47, .12, .4, .04), steam);
    c.drawPath(Path()..moveTo(.58, .24)..cubicTo(.51, .17, .65, .12, .58, .04), steam);
    c.drawPath(
        Path()
          ..moveTo(.17, .34)
          ..lineTo(.28, .82)
          ..quadraticBezierTo(.5, .92, .72, .82)
          ..lineTo(.83, .34)
          ..close(),
        _round(const Rect.fromLTWH(.17, .34, .66, .5)));
    c.drawPath(Path()..moveTo(.22, .55)..quadraticBezierTo(.5, .65, .78, .55), _line(_cream, .05));
    _oval(c, .5, .34, .66, .2, _light);
    _oval(c, .5, .35, .54, .14, const Color(0xFFA8622B));
  }

  void _drum(Canvas c) {
    final barrel = Path()
      ..moveTo(.24, .24)
      ..quadraticBezierTo(.06, .52, .27, .82)
      ..quadraticBezierTo(.5, .93, .73, .82)
      ..quadraticBezierTo(.94, .52, .76, .24)
      ..close();
    c.drawPath(barrel, _round(const Rect.fromLTWH(.12, .24, .76, .62)));
    c.save();
    c.clipPath(barrel);
    final lace = Path()..moveTo(.12, .3);
    for (var i = 1; i <= 8; i++) {
      lace.lineTo(.12 + i * .095, i.isOdd ? .82 : .3);
    }
    c.drawPath(lace, _line(_cream, .035));
    c.restore();
    _oval(c, .5, .24, .56, .22, _dark);
    _oval(c, .5, .23, .5, .18, _cream);
    _oval(c, .5, .23, .22, .08, AppColors.ink);
  }

  void _cap(Canvas c) {
    final cap = Path()
      ..moveTo(.12, .78)
      ..quadraticBezierTo(.14, .5, .22, .34)
      ..quadraticBezierTo(.44, .2, .7, .22)
      ..quadraticBezierTo(.88, .46, .88, .78)
      ..quadraticBezierTo(.5, .94, .12, .78)
      ..close();
    c.drawPath(cap, Paint()..color = color);
    c.save();
    c.clipPath(cap);
    Weave.paint(c, const Rect.fromLTWH(.08, .2, .84, .7),
        [_cream, _dark, _light], rows: 9, unit: .038);
    c.drawPath(cap, Paint()
      ..shader = const LinearGradient(colors: [Color(0x33FFFFFF), Color(0x00000000), Color(0x59000000)])
          .createShader(const Rect.fromLTWH(.12, .2, .76, .6)));
    c.restore();
    // The fold that gives a topi its slant
    c.drawPath(Path()..moveTo(.22, .34)..quadraticBezierTo(.5, .42, .7, .22), _line(_dark, .035));
    c.drawPath(Path()..moveTo(.12, .78)..quadraticBezierTo(.5, .94, .88, .78), _line(_dark, .05));
  }

  void _kite(Canvas c) {
    _foot(c);
    c.drawLine(const Offset(.5, .8), const Offset(.5, .6), _line(_dark, .05));
    const top = Offset(.5, .02), right = Offset(.86, .34), bottom = Offset(.5, .74), left = Offset(.14, .34), mid = Offset(.5, .34);
    void part(Offset a, Offset b, Color color) => c.drawPath(
        Path()..addPolygon([mid, a, b], true), Paint()..color = color);
    part(left, top, _light);
    part(top, right, color);
    part(right, bottom, _dark);
    part(bottom, left, color);
    c.drawLine(top, bottom, _line(_cream, .025));
    c.drawPath(Path()..moveTo(.14, .34)..quadraticBezierTo(.5, .22, .86, .34), _line(_cream, .025));
  }

  void _mountain(Canvas c) {
    _foot(c);
    c.drawPath(Path()..addPolygon(const [Offset(.1, .8), Offset(.32, .34), Offset(.55, .8)], true),
        Paint()..color = _dark);
    c.drawPath(Path()..addPolygon(const [Offset(.18, .82), Offset(.56, .06), Offset(.9, .8), Offset(.5, .88)], true),
        _round(const Rect.fromLTWH(.18, .06, .72, .8)));
    c.drawPath(
        Path()..addPolygon(const [
          Offset(.56, .06), Offset(.71, .39), Offset(.63, .34), Offset(.57, .45),
          Offset(.5, .35), Offset(.4, .42),
        ], true),
        Paint()..color = const Color(0xFFFDFEFF));
    c.drawPath(Path()..addPolygon(const [Offset(.32, .34), Offset(.39, .49), Offset(.32, .46), Offset(.25, .5)], true),
        Paint()..color = const Color(0xFFDDE8EC));
  }

  @override
  bool shouldRepaint(PawnPainter old) => old.color != color || old.shape != shape || old.outlined != outlined;
}

/// Small pictures woven into the middle of each yard on some boards.
enum Emblem { flower, lamp, kite, splash, sun, blossom }

class EmblemPainter {
  /// Draws within about [r] of [at].
  static void paint(Canvas canvas, Emblem emblem, Offset at, double r, Color color) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(r);
    final fill = Paint()..color = color;
    void petals(int n, double length, double width) {
      for (var i = 0; i < n; i++) {
        canvas.save();
        canvas.rotate(i * 2 * pi / n);
        canvas.drawOval(Rect.fromCenter(center: Offset(0, -length / 2), width: width, height: length), fill);
        canvas.restore();
      }
    }

    switch (emblem) {
      case Emblem.flower:
        petals(12, .95, .3);
        canvas.drawCircle(Offset.zero, .3, Paint()..color = AppColors.darken(color, .3));
      case Emblem.blossom:
        petals(5, .95, .55);
        canvas.drawCircle(Offset.zero, .22, Paint()..color = AppColors.lighten(color, .6));
      case Emblem.sun:
        for (var i = 0; i < 12; i++) {
          canvas.save();
          canvas.rotate(i * pi / 6);
          canvas.drawPath(Path()..addPolygon(const [Offset(-.12, -.6), Offset(0, -1), Offset(.12, -.6)], true), fill);
          canvas.restore();
        }
        canvas.drawCircle(Offset.zero, .52, fill);
      case Emblem.splash:
        const colors = [Color(0xFFE8368F), Color(0xFF7B3FC4), Color(0xFFFFB01F), Color(0xFF16A6A0)];
        const spots = [(-.35, -.3, .5), (.4, -.25, .42), (.3, .4, .46), (-.4, .42, .36), (.0, .02, .3), (.85, .15, .13), (-.85, .05, .12), (.05, -.88, .12)];
        for (final (i, (x, y, s)) in spots.indexed) {
          canvas.drawCircle(Offset(x, y), s, Paint()..color = colors[i % 4].withValues(alpha: .8));
        }
      case Emblem.lamp:
        canvas.drawPath(
            Path()..moveTo(-.85, .1)..quadraticBezierTo(-.6, .8, 0, .8)..quadraticBezierTo(.6, .8, .85, .1)..close(), fill);
        canvas.drawPath(
            Path()..moveTo(0, -1)..quadraticBezierTo(.5, -.3, 0, .05)..quadraticBezierTo(-.5, -.3, 0, -1),
            Paint()..color = const Color(0xFFFFB52E));
      case Emblem.kite:
        canvas.drawPath(
            Path()..addPolygon(const [Offset(0, -1), Offset(.7, -.25), Offset(0, .55), Offset(-.7, -.25)], true), fill);
        canvas.drawPath(
            Path()..moveTo(0, .55)..quadraticBezierTo(.35, .75, .05, 1),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = .12);
        canvas.drawLine(const Offset(0, -1), const Offset(0, .55),
            Paint()..color = AppColors.lighten(color, .6)..strokeWidth = .08);
    }
    canvas.restore();
  }
}
