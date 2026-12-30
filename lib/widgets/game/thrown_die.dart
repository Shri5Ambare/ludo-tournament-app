// lib/widgets/game/thrown_die.dart
import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../ui/die.dart';

/// The path of a die thrown from a player's plate. It slides to a stop on
/// [board], bouncing off the edges on the way.
class DieFlight {
  final int player;
  final int value;
  final Offset from;
  final Rect board;
  late final Rect _table; // everywhere it may go
  late final Offset _way; // the whole journey, as if nothing stopped it
  late final Offset _rest;

  /// [swipe] is the finger's speed in pixels a second. Without one, or with a
  /// very slow one, the die is thrown towards the middle of the board.
  DieFlight(
      {required this.player,
      required this.value,
      required this.from,
      required this.board,
      Offset swipe = Offset.zero,
      Random? random}) {
    final r = random ?? Random();
    _table = board.expandToInclude(Rect.fromCircle(center: from, radius: 1));
    if (swipe.distance < 80) {
      final aim = board.center +
          Offset(r.nextDouble() - .5, r.nextDouble() - .5) * board.width * .5;
      swipe = (aim - from) * (2.2 + r.nextDouble());
    }
    final far = (swipe.distance * .45).clamp(board.width * .9, board.width * 2.2);
    _way = swipe / swipe.distance * far.toDouble();
    final end = _bounce(from + _way);
    final land = board.deflate(board.width * .12);
    _rest = Offset(end.dx.clamp(land.left, land.right), end.dy.clamp(land.top, land.bottom)) - end;
  }

  /// Where the die is, [t] running from 0 to 1.
  Offset at(double t) {
    final gone = Curves.easeOutQuad.transform(t);
    return _bounce(from + _way * gone) + _rest * gone;
  }

  /// How high it is off the board, 1 being the top of the first bounce.
  static double heightAt(double t) =>
      sin(pi * 4 * Curves.easeOut.transform(t)).abs() * (1 - t) * (1 - t);

  Offset _bounce(Offset p) => Offset(
      _fold(p.dx, _table.left, _table.right), _fold(p.dy, _table.top, _table.bottom));

  static double _fold(double x, double low, double high) {
    final size = high - low;
    final along = (x - low) % (size * 2);
    return low + (along > size ? size * 2 - along : along);
  }
}

/// Draws a [flight], lets the number be read, then clears the die away.
class ThrownDie extends StatefulWidget {
  static const Duration stay = Duration(milliseconds: 500);
  static const Duration leave = Duration(milliseconds: 200);

  final DieFlight flight;
  final VoidCallback onDone;
  const ThrownDie({super.key, required this.flight, required this.onDone});

  @override
  State<ThrownDie> createState() => _ThrownDieState();
}

class _ThrownDieState extends State<ThrownDie> with SingleTickerProviderStateMixin {
  static const double _size = 66;
  static final Duration _all = Motion.throwDie + ThrownDie.stay + ThrownDie.leave;
  late final AnimationController _c = AnimationController(vsync: this, duration: _all)
    ..forward().then((_) => widget.onDone());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _c,
            child: Die(
                value: widget.flight.value,
                rolling: true,
                size: _size,
                pace: Motion.throwDie.inMilliseconds / Motion.roll.inMilliseconds),
            builder: (_, die) {
              final now = _all * _c.value;
              final t = (now.inMicroseconds / Motion.throwDie.inMicroseconds).clamp(0.0, 1.0);
              final left = ((_all - now).inMicroseconds / ThrownDie.leave.inMicroseconds).clamp(0.0, 1.0);
              final height = DieFlight.heightAt(t);
              final at = widget.flight.at(t) - Offset(_size / 2, _size / 2 + height * 46);
              return Stack(children: [
                Positioned(
                  left: at.dx,
                  top: at.dy,
                  child: Opacity(
                    opacity: left,
                    child: Transform.scale(scale: 1 + height * .45, child: die),
                  ),
                ),
              ]);
            },
          ),
        ),
      );
}
