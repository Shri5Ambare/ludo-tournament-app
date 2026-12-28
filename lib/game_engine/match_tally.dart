import '../models/game_models.dart';

/// What the people at this phone did during one game.
class MatchTally {
  final int cuts; // opponents' pawns sent back
  final int home; // pawns that reached the finish
  final int out; // pawns brought into play
  final int sixes;
  const MatchTally({this.cuts = 0, this.home = 0, this.out = 0, this.sixes = 0});

  MatchTally operator +(MatchTally o) => MatchTally(
      cuts: cuts + o.cuts, home: home + o.home, out: out + o.out, sixes: sixes + o.sixes);

  static MatchTally ofRoll(Player player, int value) =>
      MatchTally(sixes: player.type == PlayerType.human && value == 6 ? 1 : 0);

  /// What the player on turn in [before] achieved by getting to [after].
  static MatchTally ofMove(GameState before, GameState after) {
    final me = before.currentPlayer;
    if (me.type != PlayerType.human) return const MatchTally();
    final now = after.players[me.index];
    var cuts = 0, out = 0;
    for (final p in before.players) {
      if (p.index == me.index) continue;
      final sentBack =
          after.players[p.index].homeTokens.length - p.homeTokens.length;
      if (sentBack > 0) cuts += sentBack;
    }
    for (var i = 0; i < me.tokens.length; i++) {
      if (me.tokens[i].isAtHome && !now.tokens[i].isAtHome) out++;
    }
    return MatchTally(
        cuts: cuts, out: out, home: now.finishedTokenCount - me.finishedTokenCount);
  }
}
