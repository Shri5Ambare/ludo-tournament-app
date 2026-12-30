// lib/widgets/board/road_signs.dart
import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/constants/board_paths.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../game_engine/game_engine.dart';
import '../../models/game_models.dart';
import 'ludo_board_widget.dart';

enum SignKind { gateOpens, gateKnock, pairBump }

/// Something a gate or a pair of pawns does between two game states.
class SignMove {
  static const Duration length = Duration(milliseconds: 900);

  final SignKind kind;
  final int place; // a gate's seat, or a pair's square on the main path
  final Duration start;
  const SignMove(this.kind, this.place, [this.start = Duration.zero]);

  static List<SignMove> between(
      GameState before, GameState after, List<PawnMotion> motions) {
    if (before.players.length != after.players.length) return const [];
    final rules = after.customRules;
    final moves = <SignMove>[];
    for (final p in after.players) {
      if (!GameEngine.homeClosed(before.players[p.index], rules)) continue;
      if (!GameEngine.homeClosed(p, rules)) {
        // Once the cut pawn is back in its yard
        moves.add(SignMove(SignKind.gateOpens, p.seat, Motion.total(motions)));
      } else if (Motion.passesGate([
        for (final m in motions)
          if (m.playerIndex == p.index) m
      ])
          case final at?) {
        moves.add(SignMove(SignKind.gateKnock, p.seat, at));
      }
    }
    // The number has been read: show what stands in the way
    if (rules.pairsBlock && before.isRolling && !after.isRolling) {
      final mover = before.currentPlayer;
      moves.addAll({
        for (final t in mover.tokens)
          GameEngine.blockedAt(before.players, mover, t, after.lastDiceValue, rules)
      }.whereType<int>().map((square) => SignMove(SignKind.pairBump, square)));
    }
    return moves;
  }
}

/// The gate across a home lane whose player hasn't cut a pawn yet.
class Gate {
  final int seat;
  final double open; // 0 shut, 1 gone
  final double knock; // 0 just hit, 1 still
  const Gate(this.seat, {this.open = 0, this.knock = 1});
}

class GatePainter extends CustomPainter {
  final BoardGeometry g;
  final List<Gate> gates;
  const GatePainter(this.g, this.gates);

  static const _post = Color(0xFF5A3418);
  static const _plank = Color(0xFFD9A066);
  static const _grain = Color(0xFFB57A42);

  @override
  void paint(Canvas canvas, Size size) {
    for (final gate in gates) {
      final lane = BoardPaths.homeColumns[gate.seat]!;
      final first = g.cell(lane[0]), way = g.cell(lane[1]) - first;
      canvas.save();
      canvas.translate(first.dx, first.dy);
      canvas.scale(g.unit);
      // Work with the lane running up the page
      canvas.save();
      canvas.rotate(way.direction + pi / 2);
      _paintLane(canvas, gate.open);
      canvas.translate(sin(gate.knock * pi * 6) * .1 * (1 - gate.knock), 0);
      _paintLeaves(canvas, gate.open);
      canvas.restore();
      _paintLock(canvas, gate);
      canvas.restore();
    }
  }

  /// A shaded lane, so it reads as closed all the way.
  void _paintLane(Canvas canvas, double open) {
    const lane = Rect.fromLTRB(-.5, -4.5, .5, .5);
    canvas.save();
    canvas.clipRect(lane);
    canvas.drawRect(lane, Paint()..color = AppColors.ink.withValues(alpha: .3 * (1 - open)));
    final stripe = Paint()
      ..color = AppColors.ink.withValues(alpha: .22 * (1 - open))
      ..strokeWidth = .16;
    for (var y = -5.0; y < 1.5; y += .5) {
      canvas.drawLine(Offset(-.6, y), Offset(.6, y - 1.2), stripe);
    }
    canvas.restore();
  }

  void _paintLeaves(Canvas canvas, double open) {
    final swing = Curves.easeInOut.transform(((open - .25) / .5).clamp(0.0, 1.0));
    final gone = ((open - .75) / .25).clamp(0.0, 1.0);
    Paint fill(Color c) => Paint()..color = c.withValues(alpha: 1 - gone);
    final width = .47 * cos(swing * pi / 2);
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(side, 1); // both leaves drawn as the right-hand one
      final leaf = Rect.fromLTRB(.5 - width, -.4, .5, .4);
      canvas.drawRect(leaf, fill(_plank));
      for (final y in const [-.2, .14]) {
        canvas.drawRect(Rect.fromLTWH(leaf.left, y, leaf.width, .1), fill(_grain));
      }
      canvas.drawRect(Rect.fromLTRB(leaf.left, -.4, leaf.left + .05, .4), fill(_post));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTRB(.42, -.52, .6, .52), const Radius.circular(.07)),
          fill(_post));
      canvas.restore();
    }
  }

  /// Upright whichever way the lane runs. It springs open first.
  void _paintLock(Canvas canvas, Gate gate) {
    final undo = (gate.open / .3).clamp(0.0, 1.0);
    final fall = ((gate.open - .25) / .35).clamp(0.0, 1.0);
    if (gate.open > 0) {
      final ring = ((gate.open - .15) / .6).clamp(0.0, 1.0);
      if (ring > 0 && ring < 1) {
        canvas.drawCircle(
            Offset.zero,
            .4 + 1.3 * Curves.easeOut.transform(ring),
            Paint()
              ..color = AppColors.marigold.withValues(alpha: 1 - ring)
              ..style = PaintingStyle.stroke
              ..strokeWidth = .22 * (1 - ring));
      }
    }
    if (fall >= 1) return;
    final alpha = 1 - fall;
    final hit = gate.knock < 1 ? sin(gate.knock * pi) : 0.0;
    canvas.save();
    canvas.translate(sin(gate.knock * pi * 6) * .1 * (1 - gate.knock), fall * .5);
    canvas.scale(1 + .35 * hit);
    void shackle(Color c, double w) => canvas.drawPath(
        Path()
          ..moveTo(-.13, 0)
          ..lineTo(-.13, -.12 - .1 * undo)
          ..arcToPoint(Offset(.13, -.12 - .1 * undo), radius: const Radius.circular(.13))
          ..lineTo(.13, -.1 * undo),
        Paint()
          ..color = c.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w);
    final body = RRect.fromRectAndRadius(
        const Rect.fromLTRB(-.25, -.06, .25, .32), const Radius.circular(.08));
    // A white edge keeps it clear of the planks
    shackle(AppColors.cotton, .2);
    canvas.drawRRect(body.inflate(.06), Paint()..color = AppColors.cotton.withValues(alpha: alpha));
    shackle(AppColors.ink, .09);
    canvas.drawRRect(
        body,
        Paint()
          ..color = Color.lerp(AppColors.marigold, AppColors.error, hit)!
              .withValues(alpha: alpha));
    final hole = Paint()..color = AppColors.ink.withValues(alpha: alpha);
    canvas.drawCircle(const Offset(0, .09), .065, hole);
    canvas.drawRect(const Rect.fromLTRB(-.03, .1, .03, .22), hole);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GatePainter old) => true;
}

/// Two pawns of one player on a square, where the rules protect them.
class PairSign {
  final Token token;
  final Offset at;
  final bool blocks; // closes the road, rather than only being safe
  final double bump; // 0 just hit, 1 still
  const PairSign(this.token, this.at, {required this.blocks, this.bump = 1});
}

class PairPainter extends CustomPainter {
  final BoardGeometry g;
  final List<PairSign> pairs;
  const PairPainter(this.g, this.pairs);

  @override
  void paint(Canvas canvas, Size size) {
    for (final pair in pairs) {
      canvas.save();
      canvas.translate(pair.at.dx, pair.at.dy);
      canvas.scale(g.unit);
      pair.blocks ? _barrier(canvas, pair.bump) : _shield(canvas);
      canvas.restore();
    }
  }

  /// A striped road barrier in front of the pawns' feet.
  void _barrier(Canvas canvas, double bump) {
    final hit = bump < 1 ? sin(bump * pi) : 0.0;
    canvas.translate(sin(bump * pi * 6) * .12 * (1 - bump), .3);
    canvas.scale(1 + .3 * hit);
    final bar = RRect.fromRectAndRadius(
        const Rect.fromLTRB(-.56, -.14, .56, .14), const Radius.circular(.07));
    final legs = Paint()..color = AppColors.ink;
    canvas.drawRect(const Rect.fromLTRB(-.42, 0, -.32, .28), legs);
    canvas.drawRect(const Rect.fromLTRB(.32, 0, .42, .28), legs);
    canvas.drawRRect(bar.inflate(.06), Paint()..color = AppColors.cotton);
    canvas.save();
    canvas.clipRRect(bar);
    canvas.drawRRect(
        bar, Paint()..color = Color.lerp(AppColors.marigold, AppColors.error, hit)!);
    final stripe = Paint()
      ..color = AppColors.ink
      ..strokeWidth = .13;
    for (var x = -.7; x < .8; x += .32) {
      canvas.drawLine(Offset(x, .2), Offset(x + .24, -.2), stripe);
    }
    canvas.restore();
  }

  void _shield(Canvas canvas) {
    canvas.translate(0, .22);
    Path shape(double s) => Path()
      ..moveTo(0, -.3 * s)
      ..lineTo(.25 * s, -.2 * s)
      ..quadraticBezierTo(.26 * s, .14 * s, 0, .32 * s)
      ..quadraticBezierTo(-.26 * s, .14 * s, -.25 * s, -.2 * s)
      ..close();
    canvas.drawPath(shape(1.3), Paint()..color = AppColors.cotton);
    canvas.drawPath(shape(1), Paint()..color = AppColors.primary);
    canvas.drawPath(
        Path()
          ..moveTo(-.1, .01)
          ..lineTo(-.02, .1)
          ..lineTo(.12, -.08),
        Paint()
          ..color = AppColors.cotton
          ..style = PaintingStyle.stroke
          ..strokeWidth = .07);
  }

  @override
  bool shouldRepaint(PairPainter old) => true;
}
