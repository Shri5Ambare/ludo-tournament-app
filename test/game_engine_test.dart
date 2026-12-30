import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/ai/ai_engine.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';
import 'package:ludo_tournament_app/core/constants/board_paths.dart';
import 'package:ludo_tournament_app/core/motion.dart';
import 'package:ludo_tournament_app/game_engine/game_engine.dart';
import 'package:ludo_tournament_app/models/game_models.dart';

GameState newGame(int players,
        {String mode = GameMode.classic, CustomRules rules = const CustomRules()}) =>
    GameEngine.createInitialState(
      playerConfigs: List.generate(players, (i) => {'name': 'P$i'}),
      gameMode: mode,
      customRules: rules,
    );

/// Puts a token on the board; [position] 58 means finished.
GameState place(GameState s, int player, int token, int position) {
  final players = List<Player>.from(s.players);
  final tokens = List<Token>.from(players[player].tokens);
  tokens[token] = tokens[token].copyWith(
    state: position == 58
        ? TokenState.finished
        : BoardPaths.isSafePosition(players[player].seat, position)
            ? TokenState.safe
            : TokenState.active,
    position: position,
  );
  players[player] = players[player].copyWith(tokens: tokens);
  return s.copyWith(players: players);
}

GameState playToEnd(GameState s, {String difficulty = AIDifficulty.medium}) {
  for (var i = 0; i < 40000 && !s.isFinished; i++) {
    s = s.hasRolled
        ? GameEngine.moveToken(
            s,
            AIEngine.chooseToken(
              player: s.currentPlayer,
              movableTokenIds: s.movableTokenIds,
              allPlayers: s.players,
              diceValue: s.diceValue,
              difficulty: difficulty,
              rules: s.customRules,
            ))
        : GameEngine.applyDiceRoll(s, GameEngine.rollDice());
  }
  return s;
}

void main() {
  group('full games', () {
    for (final mode in [GameMode.classic, GameMode.quick, GameMode.master]) {
      for (final difficulty in [AIDifficulty.easy, AIDifficulty.medium, AIDifficulty.hard]) {
        test('$mode/$difficulty finishes with ranks 1..n', () {
          for (final n in [2, 3, 4]) {
            for (var i = 0; i < 40; i++) {
              final end = playToEnd(newGame(n, mode: mode), difficulty: difficulty);
              expect(end.isFinished, isTrue);
              expect(end.players.map((p) => p.rank).toList()..sort(),
                  List.generate(n, (i) => i + 1));
              expect(end.rankedPlayers.first.index, end.winnerId);
            }
          }
        });
      }
    }

    test('requiring a cut before the home lane never deadlocks', () {
      const rules = CustomRules(mustCutToEnterHomeLane: true);
      for (var i = 0; i < 100; i++) {
        expect(playToEnd(newGame(2, rules: rules)).isFinished, isTrue);
      }
    });
  });

  group('home lane', () {
    test('every step moves to a neighbouring square', () {
      for (var p = 0; p < 4; p++) {
        var pos = 0;
        while (true) {
          final next = BoardPaths.advance(pos, 1)!;
          if (next == BoardPaths.finishStep) break;
          List<int> cell(int at) => Token(
                  id: 0, playerIndex: p, state: TokenState.active, position: at)
              .boardCell;
          final a = cell(pos), b = cell(next);
          final dRow = (a[0] - b[0]).abs(), dCol = (a[1] - b[1]).abs();
          // Arms of the board meet diagonally, on the main path only
          final limit = next >= BoardPaths.homeLaneStart ? 1 : 2;
          expect(dRow + dCol, lessThanOrEqualTo(limit), reason: 'player $p step $pos');
          pos = next;
        }
      }
    });

    test('needs an exact roll to finish', () {
      expect(BoardPaths.advance(50, 6), BoardPaths.finishStep);
      expect(BoardPaths.advance(56, 1), BoardPaths.finishStep);
      expect(BoardPaths.advance(56, 2), isNull);
    });

    test('tokens that may not enter keep circling', () {
      expect(BoardPaths.advance(50, 1, canEnterHomeLane: false), 51);
      expect(BoardPaths.advance(50, 2, canEnterHomeLane: false), 0);
      expect(BoardPaths.advance(51, 3), 2);
    });
  });

  group('streak rules', () {
    test('three sixes trigger on the third six, then start over', () {
      var s = place(place(newGame(2), 0, 0, 1), 0, 1, 3);
      bool fired() => s.eventLog.any((e) => e.contains('rolled 3 sixes'));
      GameState six(GameState s) =>
          GameEngine.moveToken(GameEngine.applyDiceRoll(s, 6), 0);
      s = six(s);
      expect(fired(), isFalse);
      s = six(s);
      expect(fired(), isFalse);
      s = six(s);
      expect(fired(), isTrue);
      expect(s.consecutiveSixes, 0);
    });

    test('three sixes end the turn in Master mode', () {
      var s = place(place(newGame(2, mode: GameMode.master), 0, 0, 1), 0, 1, 3);
      for (var i = 0; i < 3; i++) {
        expect(s.currentPlayerIndex, 0);
        s = GameEngine.applyDiceRoll(s, 6);
        if (s.hasRolled) s = GameEngine.moveToken(s, 0); // the third isn't played
      }
      expect(s.currentPlayerIndex, 1);
      expect(s.players[0].tokens[0].position, 13);
    });

    test("three 1s across a player's own turns can send their lead token home", () {
      const rules = CustomRules(tripleOneKillsOwn: true, tripleOneSkipsTurn: true);
      var s = place(place(newGame(2, rules: rules), 0, 0, 20), 0, 1, 3);
      for (var i = 0; i < 2; i++) {
        s = GameEngine.moveToken(GameEngine.applyDiceRoll(s, 1), 0);
        s = GameEngine.applyDiceRoll(s, 3); // opponent has nothing to move
      }
      expect(s.players[0].tokens[0].position, 22);
      s = GameEngine.applyDiceRoll(s, 1);
      expect(s.players[0].tokens[0].isAtHome, isTrue);
      expect(s.players[0].tokens[1].position, 3);
      expect(s.currentPlayerIndex, 1);
      expect(s.players[0].consecutiveOnes, 0);
    });

    test('any other roll resets the streak of 1s', () {
      var s = place(newGame(2), 0, 0, 20);
      s = GameEngine.applyDiceRoll(s, 1);
      if (s.phase == GamePhase.moving) s = GameEngine.moveToken(s, 0);
      expect(s.players[0].consecutiveOnes, 1);
      s = GameEngine.applyDiceRoll(s, 3);
      s = GameEngine.applyDiceRoll(s, 2);
      expect(s.players[0].consecutiveOnes, 0);
    });
  });

  test('the rolled value stays visible after the turn moves on', () {
    final s = GameEngine.applyDiceRoll(newGame(2), 4);
    expect(s.currentPlayerIndex, 1);
    expect(s.lastDiceValue, 4);
  });

  test('quick mode is won with two tokens home', () {
    var s = place(place(newGame(2, mode: GameMode.quick), 0, 0, 58), 0, 1, 56);
    s = GameEngine.applyDiceRoll(s, 1);
    if (s.phase == GamePhase.moving) s = GameEngine.moveToken(s, 1);
    expect(s.isFinished, isTrue);
    expect(s.players.map((p) => p.rank), [1, 2]);
  });

  group('pawn motion', () {
    test('visits every square, including the turn into the home lane', () {
      final before = place(newGame(2), 0, 0, 48);
      final m = Motion.between(before, place(before, 0, 0, 54)).single;
      expect(m.steps, [48, 49, 50, 52, 53, 54]);
      expect(m.length, Motion.hop * 5);
    });

    test('a cut pawn waits for the attacker to land before going home', () {
      final before = place(place(newGame(2), 0, 0, 25), 1, 0, 1);
      final after = GameEngine.applyDiceRoll(before, 2);
      final motions = Motion.between(before, after);
      expect(motions.map((m) => m.playerIndex), [0, 1]);
      expect(motions[1].start, motions[0].end);
      expect(motions[1].hops, isFalse);
    });

    test('covers every move of whole games', () {
      for (var i = 0; i < 30; i++) {
        var s = newGame(4);
        while (!s.isFinished) {
          final next = s.hasRolled
              ? GameEngine.moveToken(s, s.movableTokenIds.first)
              : GameEngine.applyDiceRoll(s, GameEngine.rollDice());
          for (final m in Motion.between(s, next)) {
            expect(m.steps.length, inInclusiveRange(2, 7));
          }
          s = next;
        }
      }
    });
  });

  test('a cut sends the opponent home and grants another roll', () {
    // Two players sit opposite, so Yellow at 1 is on the same square as Red at 27
    var s = place(place(newGame(2), 0, 0, 25), 1, 0, 1);
    expect(s.players[1].seat, 2);
    s = GameEngine.applyDiceRoll(s, 2);
    expect(s.players[1].tokens[0].isAtHome, isTrue);
    expect(s.players[0].hasCut, isTrue);
    expect(s.currentPlayerIndex, 0);
  });
}
