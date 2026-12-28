import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cup_provider.dart';
import 'pawn.dart';
import 'weave.dart';

/// A cup's trophy: its metal, with the cup's own board woven round the base.
/// Trophies not won yet are plain shapes.
class Trophy extends StatelessWidget {
  final Cup cup;
  final double size;
  final bool won;
  const Trophy(this.cup, {super.key, required this.size, this.won = true});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _TrophyPainter(cup, won));
}

class _TrophyPainter extends CustomPainter {
  final Cup cup;
  final bool won;
  const _TrophyPainter(this.cup, this.won);

  static const _base = Rect.fromLTWH(.26, .78, .48, .15);

  Path get _bowl => Path()
    ..moveTo(.27, .13)
    ..lineTo(.73, .13)
    ..cubicTo(.75, .42, .66, .58, .5, .6)
    ..cubicTo(.34, .58, .25, .42, .27, .13)
    ..close();

  Path get _stem => Path()
    ..moveTo(.455, .57)
    ..lineTo(.545, .57)
    ..quadraticBezierTo(.54, .7, .64, .79)
    ..lineTo(.36, .79)
    ..quadraticBezierTo(.46, .7, .455, .57)
    ..close();

  Path get _handles => Path()
    ..moveTo(.28, .2)
    ..cubicTo(.06, .16, .08, .46, .34, .47)
    ..moveTo(.72, .2)
    ..cubicTo(.94, .16, .92, .46, .66, .47);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .055;
    const rim = Rect.fromLTWH(.24, .085, .52, .085);

    if (!won) {
      const plain = AppColors.cottonEdge;
      canvas.drawPath(_handles, line..color = plain);
      final fill = Paint()..color = plain;
      canvas.drawPath(_bowl, fill);
      canvas.drawPath(_stem, fill);
      canvas.drawOval(rim, fill);
      canvas.drawRRect(RRect.fromRectAndRadius(_base, const Radius.circular(.03)), fill);
      canvas.restore();
      return;
    }

    final metal = cup.metal;
    final dark = AppColors.darken(metal, .4), light = AppColors.lighten(metal, .6);
    Paint shade(Rect r) => Paint()
      ..shader = LinearGradient(
              colors: [light, metal, dark], stops: const [0, .45, 1])
          .createShader(r);

    canvas.drawOval(const Rect.fromLTWH(.2, .87, .66, .11), Paint()..color = const Color(0x40000000));
    canvas.drawPath(_handles, line..color = dark);
    canvas.drawPath(_handles.shift(const Offset(-.006, -.008)), line..color = metal..strokeWidth = .035);
    canvas.drawPath(_stem, shade(const Rect.fromLTWH(.36, .57, .28, .2)));
    canvas.drawPath(_bowl, shade(const Rect.fromLTWH(.25, .13, .5, .47)));
    canvas.drawOval(rim, Paint()..color = metal);
    canvas.drawOval(rim.deflate(.018), Paint()..color = dark);

    // The mark of the board it was won on, or a plain diamond
    const at = Offset(.5, .34);
    final board = cup.board;
    if (board.emblem != null) {
      canvas.drawCircle(at, .125, Paint()..color = board.cloth);
      EmblemPainter.paint(canvas, board.emblem!, at, .092, board.emblemColor);
    } else {
      canvas.drawPath(
          Path()..addPolygon(const [Offset(.5, .22), Offset(.6, .34), Offset(.5, .46), Offset(.4, .34)], true),
          Paint()..color = board.hem);
      canvas.drawPath(
          Path()..addPolygon(const [Offset(.5, .28), Offset(.55, .34), Offset(.5, .4), Offset(.45, .34)], true),
          Paint()..color = board.threads.first);
    }

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(_base, const Radius.circular(.03)));
    canvas.drawRect(_base, Paint()..color = board.hem);
    Weave.paint(canvas, _base, board.threads);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrophyPainter old) => old.cup.id != cup.id || old.won != won;
}
