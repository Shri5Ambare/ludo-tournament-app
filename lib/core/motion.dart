// lib/core/motion.dart
import '../models/game_models.dart';
import 'constants/board_paths.dart';

/// One pawn's journey between two game states.
class PawnMotion {
  final int playerIndex;
  final int tokenId;
  final List<int> steps; // positions visited, starting where the pawn stood
  final Duration start;
  final bool hops; // false when a cut pawn runs back to its yard
  final double pace;

  const PawnMotion(this.playerIndex, this.tokenId, this.steps, this.start,
      this.hops, this.pace);

  Duration get length =>
      (hops ? Motion.hop * (steps.length - 1) : Motion.sentHome(steps.first)) * pace;
  Duration get end => start + length;
}

/// Timings shared by the rules (which wait) and the board (which animates), so
/// the next turn never starts before the pawns have landed.
class Motion {
  static const Duration roll = Duration(milliseconds: 650);
  /// A die thrown across the board, until it lies still.
  static const Duration throwDie = Duration(milliseconds: 950);
  static const Duration readRoll = Duration(milliseconds: 200);
  static const Duration readNoMove = Duration(milliseconds: 750);
  static const Duration hop = Duration(milliseconds: 150);

  /// A cut pawn runs all the way back, so a longer way takes a little longer.
  static Duration sentHome(int from) => Duration(milliseconds: 480 + 9 * from);
  static const Duration botThinks = Duration(milliseconds: 450);
  static const Duration autoRollWaits = Duration(milliseconds: 650);

  static const double fastPace = .4;

  /// Multiplies every duration in the current player's turn.
  static double paceOf(GameState s) =>
      s.fastBots && s.currentPlayer.isAI ? fastPace : 1;

  static List<PawnMotion> between(GameState before, GameState after) {
    if (before.players.length != after.players.length) return const [];
    final pace = paceOf(before);
    final forward = <PawnMotion>[];
    final sentHome = <(int, int, int)>[];
    for (final p in after.players) {
      for (var i = 0; i < p.tokens.length; i++) {
        final was = before.players[p.index].tokens[i], now = p.tokens[i];
        if (was.position == now.position || was.id != now.id) continue;
        if (now.isAtHome) {
          sentHome.add((p.index, now.id, was.position));
        } else {
          forward.add(PawnMotion(
              p.index, now.id, _path(was, now), Duration.zero, true, pace));
        }
      }
    }
    final landed = forward.fold(
        Duration.zero, (Duration d, m) => m.end > d ? m.end : d);
    return [
      ...forward,
      for (final (player, token, from) in sentHome)
        PawnMotion(player, token, [from, -1], landed, false, pace),
    ];
  }

  /// When a pawn walks past its own home lane without turning in.
  static Duration? passesGate(List<PawnMotion> motions) {
    for (final m in motions) {
      final at = m.steps.indexOf(BoardPaths.lastStepBeforeLane + 1);
      if (m.hops && at > 0) return m.start + hop * (at - 1) * m.pace;
    }
    return null;
  }

  static Duration total(List<PawnMotion> motions) =>
      motions.fold(Duration.zero, (Duration d, m) => m.end > d ? m.end : d);

  static List<int> _path(Token was, Token now) {
    if (was.isAtHome) return [-1, now.position];
    final target = now.isFinished ? BoardPaths.finishStep : now.position;
    final entersLane = target >= BoardPaths.homeLaneStart;
    final path = [was.position];
    while (path.last != target && path.length <= 6) {
      final next =
          BoardPaths.advance(path.last, 1, canEnterHomeLane: entersLane);
      if (next == null) break;
      path.add(next);
    }
    return path.last == target ? path : [was.position, target];
  }
}
