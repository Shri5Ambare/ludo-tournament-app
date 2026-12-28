import '../core/constants/app_constants.dart';
import '../models/game_models.dart';

/// Dice that fall the same way for everyone who plays the same [seed]. Each
/// player has their own run of numbers, so different moves don't change them.
class ChallengeDice {
  final int seed;
  const ChallengeDice(this.seed);

  /// The [n]th roll, from 0, of player [player].
  int roll(int player, int n) => _mix(seed * 4096 + player * 1024 + n) % 6 + 1;

  /// Whether both sides can bring a pawn out within two rolls, so a challenge
  /// never starts with a long wait.
  bool get startsWell => [0, 1].every((p) => [0, 1].any((n) {
        final v = roll(p, n);
        return v == 1 || v == 6;
      }));

  // Our own mixing (murmur3), because Dart's Random may change between versions
  static int _mix(int x) {
    var h = (x ^ (x ~/ 0x100000000)) & 0xffffffff;
    h = _mul(h ^ (h >> 16), 0x85ebca6b);
    h = _mul(h ^ (h >> 13), 0xc2b2ae35);
    return h ^ (h >> 16);
  }

  static int _mul(int a, int b) =>
      ((a & 0xffff) * b + ((((a >> 16) * b) & 0xffff) * 0x10000)) & 0xffffffff;
}

/// How many squares ahead of the bot the player ended. Winning is always above
/// zero, and cutting the bot late in the game counts twice over.
int squaresAhead(GameState s, int player) {
  final mine = _squares(s.players[player]);
  return mine - _squares(s.players.firstWhere((p) => p.index != player));
}

/// Squares covered by the pawns that count towards winning.
int _squares(Player p) {
  final steps = [
    for (final t in p.tokens) t.isAtHome ? 0 : (t.position + 1).clamp(0, 58)
  ]..sort((a, b) => b.compareTo(a));
  return steps.take(p.tokensToWin).fold(0, (a, b) => a + b);
}

/// A challenge as text to send: the dice, the game type, a score and a name.
/// For example LUDO-K7PM3XQ2-Asha.
class ChallengeCode {
  static const int seeds = 1 << 20;
  static const int maxName = 14;
  static const _letters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final int seed;
  final String gameMode;
  final int score;
  final String? name;
  const ChallengeCode(
      {required this.seed, required this.gameMode, required this.score, this.name});

  String encode() {
    // seed 20 bits, quick 1, score 9, check 10: eight letters of 5 bits
    final data = seed * 1024 + (gameMode == GameMode.quick ? 512 : 0) + score + 256;
    final all = data * 1024 + _check(data);
    final text = StringBuffer();
    for (var i = 7; i >= 0; i--) {
      text.write(_letters[(all ~/ _pow32(i)) % 32]);
    }
    final who = _clean(name);
    return 'LUDO-$text${who.isEmpty ? '' : '-$who'}';
  }

  /// Finds a code in [text], which may be a whole message. Null if there is
  /// none, or if it was mistyped.
  static ChallengeCode? find(String text) {
    final pattern = RegExp(r'(?:LUDO-)?\b([0-9A-Z]{8})(?:-([^\s-]{1,14}))?', caseSensitive: false);
    for (final m in pattern.allMatches(text)) {
      final code = _decode(m[1]!, m[2]);
      if (code != null) return code;
    }
    return null;
  }

  static ChallengeCode? _decode(String letters, String? name) {
    var all = 0;
    for (final c in letters
        .toUpperCase()
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1')
        .split('')) {
      final v = _letters.indexOf(c);
      if (v < 0) return null;
      all = all * 32 + v;
    }
    final data = all ~/ 1024;
    if (all % 1024 != _check(data)) return null;
    return ChallengeCode(
      seed: data ~/ 1024,
      gameMode: data % 1024 >= 512 ? GameMode.quick : GameMode.classic,
      score: data % 512 - 256,
      name: name?.replaceAll('_', ' '),
    );
  }

  static String _clean(String? name) {
    final s = (name ?? '').trim().replaceAll(RegExp(r'[\s-]+'), '_');
    return s.length > maxName ? s.substring(0, maxName) : s;
  }

  static int _pow32(int n) => n == 0 ? 1 : 32 * _pow32(n - 1);
  static int _check(int data) => ChallengeDice._mix(data + 7) % 1024;
}
