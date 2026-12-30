// lib/game_engine/game_engine.dart
import '../core/l10n/words.dart';
import 'dart:math';
import '../models/game_models.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/board_paths.dart';

/// Core Ludo game engine — all game logic lives here
class GameEngine {
  static final Random _random = Random();

  // ── Dice ───────────────────────────────────────────────────────────────────

  static int rollDice() => _random.nextInt(6) + 1;

  static int rollDiceForMode(String gameMode) {
    return rollDice(); // Quick mode still uses 1-6
  }

  // ── Movable tokens ─────────────────────────────────────────────────────────

  /// Whether [player] may turn into its home lane under [rules].
  static bool canEnterHomeLane(Player player, CustomRules rules) =>
      !rules.mustCutToEnterHomeLane || !rules.cutsEnabled || player.hasCut;

  /// Whether [player]'s home lane is shut until they cut a pawn.
  static bool homeClosed(Player player, CustomRules rules) =>
      !player.hasWon && !canEnterHomeLane(player, rules);

  /// Whether [diceValue] is a third six in a row that ends the turn unused.
  static bool losesTurn(GameState s, int diceValue) =>
      diceValue == 6 &&
      s.consecutiveSixes >= 2 &&
      s.customRules.tripleSixForfeit &&
      !s.customRules.tripleSixBringsCoinOut;

  /// Whether a roll of [diceValue] brings a pawn out of the yard.
  static bool bringsOut(int diceValue, CustomRules rules) =>
      rules.anyBringsCoinOut ||
      (diceValue == 1 && rules.oneBringsCoinOut) ||
      (diceValue == 6 && (rules.sixBringsCoinOut || !rules.oneBringsCoinOut));

  /// Where [token] of [player] lands with [diceValue], or null if it can't move.
  static int? destination(List<Player> players, Player player, Token token,
      int diceValue, CustomRules rules) {
    if (token.isFinished) return null;
    if (token.isAtHome) return bringsOut(diceValue, rules) ? 0 : null;
    if (blockedAt(players, player, token, diceValue, rules) != null) return null;
    final canEnter = canEnterHomeLane(player, rules);
    return BoardPaths.advance(token.position, diceValue, canEnterHomeLane: canEnter) ??
        (rules.exactHome ? null : BoardPaths.finishStep);
  }

  /// The square on the main path where another player's pair stops [token] from
  /// moving [diceValue] squares, or null if the road is free.
  static int? blockedAt(List<Player> players, Player player, Token token,
      int diceValue, CustomRules rules) {
    if (!rules.pairsBlock || !token.isActive) return null;
    final canEnter = canEnterHomeLane(player, rules);
    for (var i = 1; i <= diceValue; i++) {
      final step = BoardPaths.advance(token.position, i, canEnterHomeLane: canEnter);
      if (step == null || step >= BoardPaths.homeLaneStart) break;
      final square = (step + BoardPaths.playerStartIndex[player.seat]) % 52;
      if (players.any((p) => p.index != player.index && _isPairAt(p, square))) {
        return square;
      }
    }
    return null;
  }

  static bool _isPairAt(Player owner, int absPos) =>
      !owner.hasWon &&
      owner.tokens
              .where((t) =>
                  t.isActive &&
                  t.position < BoardPaths.homeLaneStart &&
                  (t.position + BoardPaths.playerStartIndex[owner.seat]) % 52 == absPos)
              .length >
          1;

  /// Whether a [playerIndex] token landing on [position] cuts an opponent.
  static bool wouldCut(
      List<Player> players, int playerIndex, int position, CustomRules rules) {
    if (!rules.cutsEnabled || position >= BoardPaths.homeLaneStart) return false;
    final absPos =
        (position + BoardPaths.playerStartIndex[players[playerIndex].seat]) % 52;
    if (rules.safeZonesEnabled && BoardPaths.safePositions.contains(absPos)) {
      return false;
    }
    return players.any((p) =>
        p.index != playerIndex &&
        p.tokens.any((t) => _isCuttableAt(p, t, absPos, rules)));
  }

  /// Players who already finished are out of the game, so in Quick mode their
  /// leftover tokens can't be cut.
  static bool _isCuttableAt(Player owner, Token t, int absPos, CustomRules rules) =>
      rules.cutsEnabled &&
      !owner.hasWon &&
      t.state == TokenState.active &&
      t.position < BoardPaths.homeLaneStart &&
      (t.position + BoardPaths.playerStartIndex[owner.seat]) % 52 == absPos &&
      !((rules.pairsAreSafe || rules.pairsBlock) && _isPairAt(owner, absPos));

  static List<int> getMovableTokens(GameState state, Player player, int diceValue) {
    final rules = state.customRules;
    final movable = <int>[];

    // Track potential cut moves for "mustCutIfCuttable" rule
    final cutMoves = <int>[];

    for (final token in player.tokens) {
      final newPos = destination(state.players, player, token, diceValue, rules);
      if (newPos == null) continue;

      movable.add(token.id);
      if (!token.isAtHome && wouldCut(state.players, player.index, newPos, rules)) {
        cutMoves.add(token.id);
      }
    }

    // Enforce "mustCutIfCuttable"
    if (rules.mustCutIfCuttable && cutMoves.isNotEmpty) {
      return cutMoves;
    }

    return movable;
  }

  // ── Move token ─────────────────────────────────────────────────────────────

  static GameState moveToken(GameState state, int tokenId) {
    var currentPlayer = state.currentPlayer;
    final tokenIndex = currentPlayer.tokens.indexWhere((t) => t.id == tokenId);
    if (tokenIndex == -1) return state;

    final token = currentPlayer.tokens[tokenIndex];
    List<Player> players = List.from(state.players);
    List<String> log = List.from(state.eventLog);
    final rules = state.customRules;

    int newPosition;
    TokenState newState;

    if (token.isAtHome) {
      newPosition = 0;
      newState = TokenState.active;
      log.add(tr('{name} brought a pawn out.', {'name': currentPlayer.name}));
    } else {
      final next = destination(players, currentPlayer, token, state.diceValue, rules);
      if (next == null) return state; // Overshoot, or the road is blocked
      newPosition = next;

      if (newPosition == BoardPaths.finishStep) {
        newState = TokenState.finished;
        newPosition = 58;
        log.add(tr('{name} got a pawn home!', {'name': currentPlayer.name}));
      } else if (newPosition >= BoardPaths.homeLaneStart) {
        newState = TokenState.safe;
        log.add(tr('{name} reached the home stretch.', {'name': currentPlayer.name}));
      } else if (rules.safeZonesEnabled && BoardPaths.isSafePosition(currentPlayer.seat, newPosition)) {
        newState = TokenState.safe;
        log.add(tr('{name} landed on a safe star.', {'name': currentPlayer.name}));
      } else {
        newState = TokenState.active;
      }
    }

    var updatedToken = token.copyWith(state: newState, position: newPosition);
    var updatedTokens = List<Token>.from(currentPlayer.tokens);
    updatedTokens[tokenIndex] = updatedToken;

    bool cutHappened = false;
    if (newState == TokenState.active) {
      final oldPlayers = List<Player>.from(players);
      players = _applyCuts(
        players: players,
        movingPlayerIndex: currentPlayer.index,
        newPosition: newPosition,
        log: log,
        rules: rules,
      );
      cutHappened = players.any((p) {
        if (p.index == currentPlayer.index) return false;
        final oldP = oldPlayers[p.index];
        return p.tokens.where((t) => t.isAtHome).length >
               oldP.tokens.where((t) => t.isAtHome).length;
      });
    }

    // With a cut needed first, say when the way home stays shut or opens
    if (homeClosed(currentPlayer, rules)) {
      if (cutHappened) {
        log.add(tr('{name} cut a pawn. The way home is open!', {'name': currentPlayer.name}));
      } else if (!token.isAtHome &&
          token.position <= BoardPaths.lastStepBeforeLane &&
          (newPosition > BoardPaths.lastStepBeforeLane || newPosition < token.position)) {
        log.add(tr('{name} must cut a pawn before going home.', {'name': currentPlayer.name}));
      }
    }

    // Update hasCut flag
    final hasCutNow = currentPlayer.hasCut || cutHappened;

    var updatedPlayer = currentPlayer.copyWith(tokens: updatedTokens, hasCut: hasCutNow);
    players[currentPlayer.index] = updatedPlayer;
    currentPlayer = updatedPlayer;

    // Rank assignment
    final hasWon = updatedPlayer.hasWon;
    int? winnerId;
    if (hasWon) {
      final rank = players.where((p) => p.rank > 0).length + 1;
      updatedPlayer = updatedPlayer.copyWith(rank: rank);
      players[currentPlayer.index] = updatedPlayer;
      log.add(tr('{name} finished in place {n}.', {'name': currentPlayer.name, 'n': rank}));
      if (rank == 1) winnerId = currentPlayer.index;
    }

    // Whoever is still on the board when the game ends is placed by how far
    // their pawns have come.
    final gameOver = _isGameOver(players, rules);
    if (gameOver) {
      final left = players.where((p) => p.rank == 0).toList()
        ..sort((a, b) {
          final further = _progress(b).compareTo(_progress(a));
          return further != 0 ? further : a.index.compareTo(b.index);
        });
      var rank = players.length - left.length;
      for (final p in left) {
        players[p.index] = p.copyWith(rank: ++rank);
      }
    }

    // Extra turn rules
    bool extraTurn = false;
    if (state.diceValue == 6 && rules.sixGivesExtraTurn) extraTurn = true;
    if (state.diceValue == 1 && rules.oneGivesExtraTurn) extraTurn = true;
    if (cutHappened && rules.cutGrantsExtraTurn) extraTurn = true;
    if (newState == TokenState.finished && rules.homeGrantsExtraTurn) extraTurn = true;
    
    // Avoid infinite play if won
    if (hasWon) extraTurn = false;
    
    // applyDiceRoll already counted this roll
    int consSixes = (state.diceValue == 6 && extraTurn) ? state.consecutiveSixes : 0;

    // Handle 3 sixes
    if (consSixes >= 3) {
      consSixes = 0; // Start a new streak
      if (rules.tripleSixBringsCoinOut) {
         log.add(tr('{name} rolled 3 sixes and brought a pawn out.', {'name': currentPlayer.name}));
         final homeIndexes = updatedTokens.where((t) => t.isAtHome).map((t) => t.id).toList();
         if (homeIndexes.isNotEmpty) {
           updatedTokens[homeIndexes.first] = updatedTokens[homeIndexes.first].copyWith(
             state: TokenState.active, position: 0
           );
           players[currentPlayer.index] = updatedPlayer.copyWith(tokens: updatedTokens);
         }
      }
      
      if (rules.tripleSixForfeit) {
        log.add(tr('{name} rolled 3 sixes and lost the turn.', {'name': currentPlayer.name}));
        extraTurn = false;
      }
    }

    if (extraTurn) {
      // After a cut or a pawn home, that is the news worth showing
      if (!cutHappened && newState != TokenState.finished) {
        log.add(tr('{name} got another roll.', {'name': currentPlayer.name}));
      }
      return state.copyWith(
        players: players,
        diceValue: 0,
        hasRolled: false,
        phase: GamePhase.rolling,
        movableTokenIds: [],
        consecutiveSixes: consSixes,
        eventLog: _trimLog(log),
        winnerId: winnerId,
      );
    }

    return state.copyWith(
      players: players,
      currentPlayerIndex: _nextActivePlayer(players, currentPlayer.index),
      diceValue: 0,
      hasRolled: false,
      phase: gameOver ? GamePhase.finished : GamePhase.rolling,
      movableTokenIds: [],
      consecutiveSixes: 0,
      eventLog: _trimLog(log),
      winnerId: winnerId,
    );
  }

  // ── Apply dice roll ────────────────────────────────────────────────────────

  static GameState applyDiceRoll(GameState state, int diceValue) {
    final player = state.currentPlayer;
    final rules = state.customRules;
    List<String> log = List.from(state.eventLog);
    log.add(tr('{name} rolled a {n}', {'name': player.name, 'n': diceValue}));

    // Rolling a 1 ends the turn, so the streak is counted across the player's own turns
    final int consOnes = (diceValue == 1) ? player.consecutiveOnes + 1 : 0;
    final int consSixes = (diceValue == 6) ? state.consecutiveSixes + 1 : 0;
    
    List<Player> players = List.from(state.players);
    players[player.index] =
        player.copyWith(consecutiveOnes: consOnes >= 3 ? 0 : consOnes);

    // Rule: 3 consecutive 1s
    if (consOnes >= 3) {
      bool skipTurn = false;
      
      if (rules.tripleOneKillsOwn) {
        log.add(tr('{name} rolled 3 ones. The lead pawn went back.', {'name': player.name}));
        // Kill furthest active token
        final activeTokens = player.activeTokens;
        if (activeTokens.isNotEmpty) {
           activeTokens.sort((a, b) => b.position.compareTo(a.position));
           final furthest = activeTokens.first;
           final updatedTokens = List<Token>.from(player.tokens);
           final idx = updatedTokens.indexWhere((t) => t.id == furthest.id);
           updatedTokens[idx] = furthest.copyWith(state: TokenState.home, position: -1);
           players[player.index] =
               players[player.index].copyWith(tokens: updatedTokens);
        }
      }
      
      if (rules.tripleOneSkipsTurn) skipTurn = true;
      
      if (skipTurn) {
        log.add(tr('{name} rolled 3 ones and lost the turn.', {'name': player.name}));
        return state.copyWith(
          players: players,
          diceValue: 0, // Reset
          lastDiceValue: diceValue,
          hasRolled: false,
          currentPlayerIndex: _nextActivePlayer(players, player.index),
          phase: GamePhase.rolling,
          movableTokenIds: [],
          consecutiveSixes: 0,
          eventLog: _trimLog(log),
        );
      }
    }

    if (losesTurn(state, diceValue)) {
      log.add(tr('{name} rolled 3 sixes and lost the turn.', {'name': player.name}));
      return state.copyWith(
        players: players,
        diceValue: 0,
        lastDiceValue: diceValue,
        hasRolled: false,
        currentPlayerIndex: _nextActivePlayer(players, player.index),
        phase: GamePhase.rolling,
        movableTokenIds: [],
        consecutiveSixes: 0,
        eventLog: _trimLog(log),
      );
    }

    final sWithDice = state.copyWith(
      players: players,
      diceValue: diceValue,
      lastDiceValue: diceValue,
      consecutiveSixes: consSixes,
      eventLog: _trimLog(log)
    );

    final movable = getMovableTokens(sWithDice, players[player.index], diceValue);

    if (movable.isEmpty) {
      final blocked = player.tokens
          .any((t) => blockedAt(players, player, t, diceValue, rules) != null);
      log.add(tr(blocked ? "{name} can't get past the two pawns." : '{name} had no move.',
          {'name': player.name}));
      final next = _nextActivePlayer(players, player.index);
      final s = sWithDice.copyWith(
        hasRolled: true,
        currentPlayerIndex: next,
        phase: GamePhase.rolling,
        movableTokenIds: [],
        consecutiveSixes: 0,
        eventLog: _trimLog(log),
      );
      return s.copyWith(diceValue: 0, hasRolled: false, remainingTurnSeconds: s.turnTimeSeconds);
    }

    // No need to ask when there is one pawn to move, or when every choice comes
    // to the same thing: pawns in the yard, or pawns sharing a square.
    final tokens = players[player.index].tokens;
    int standsOn(int id) => tokens.firstWhere((t) => t.id == id).position;
    if (movable.every((id) => standsOn(id) == standsOn(movable.first))) {
      final afterRoll = sWithDice.copyWith(
        hasRolled: true,
        phase: GamePhase.moving,
        movableTokenIds: movable,
      );
      return moveToken(afterRoll, movable.first);
    }

    return sWithDice.copyWith(
      hasRolled: true,
      phase: GamePhase.moving,
      movableTokenIds: movable,
    );
  }

  // ── Cuts ───────────────────────────────────────────────────────────────────

  static List<Player> _applyCuts({
    required List<Player> players,
    required int movingPlayerIndex,
    required int newPosition,
    required List<String> log,
    required CustomRules rules,
  }) {
    final updated = List<Player>.from(players);
    final movingAbsPos = (newPosition + BoardPaths.playerStartIndex[players[movingPlayerIndex].seat]) % 52;

    if (rules.safeZonesEnabled && BoardPaths.safePositions.contains(movingAbsPos)) return players;

    for (int i = 0; i < players.length; i++) {
      if (i == movingPlayerIndex) continue;
      final opponent = players[i];
      final newTokens = opponent.tokens.map((t) {
        if (!_isCuttableAt(opponent, t, movingAbsPos, rules)) return t;
        log.add(tr('{name} cut {other}!',
            {'name': players[movingPlayerIndex].name, 'other': opponent.name}));
        return t.copyWith(state: TokenState.home, position: -1);
      }).toList();
      updated[i] = opponent.copyWith(tokens: newTokens);
    }
    return updated;
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static int _nextActivePlayer(List<Player> players, int current) {
    int next = (current + 1) % players.length;
    int attempts = 0;
    while (players[next].hasWon && attempts < players.length) {
      next = (next + 1) % players.length;
      attempts++;
    }
    return next;
  }

  static bool _isGameOver(List<Player> players, CustomRules rules) =>
      rules.endAtFirstWin
          ? players.any((p) => p.hasWon)
          : players.where((p) => !p.hasWon).length <= 1;

  /// Squares covered by the pawns that count towards winning.
  static int _progress(Player p) {
    final steps = [
      for (final t in p.tokens) t.isAtHome ? 0 : t.position + 1
    ]..sort((a, b) => b.compareTo(a));
    return steps.take(p.tokensToWin).fold(0, (a, b) => a + b);
  }

  static List<String> _trimLog(List<String> log) {
    if (log.length > 30) return log.sublist(log.length - 30);
    return log;
  }

  /// Master mode is Classic with the strict rules always on: cuts are forced
  /// and a third six in a row ends the turn.
  static CustomRules rulesForMode(String gameMode, CustomRules rules) =>
      gameMode == GameMode.master
          ? rules.copyWith(mustCutIfCuttable: true, tripleSixForfeit: true)
          : rules;

  /// Plays a bots-only game to the end and returns the finished state.
  static GameState playOut(GameState state) {
    var s = state;
    while (!s.isFinished) {
      s = s.hasRolled
          ? moveToken(s, s.movableTokenIds[_random.nextInt(s.movableTokenIds.length)])
          : applyDiceRoll(s, rollDice());
    }
    return s;
  }

  // ── Create initial state ───────────────────────────────────────────────────

  static GameState createInitialState({
    required List<Map<String, dynamic>> playerConfigs,
    String gameMode = GameMode.classic,
    int turnTimerSeconds = AppConstants.defaultTurnSeconds,
    CustomRules customRules = const CustomRules(),
  }) {
    final players = playerConfigs.asMap().entries.map((e) {
      final i = e.key;
      final cfg = e.value;
      // Two players face each other across the board
      final seat = playerConfigs.length == 2 ? i * 2 : i;
      return Player(
        index: i,
        seat: seat,
        name: cfg['name'] as String? ?? BoardPaths.playerColorNames[seat],
        type: cfg['type'] as PlayerType? ?? PlayerType.human,
        aiDifficulty: cfg['difficulty'] as String? ?? AIDifficulty.medium,
        tokens: List.generate(
            AppConstants.tokensPerPlayer,
            (j) => j < customRules.startPawnsOut
                ? Token(id: j, playerIndex: i, seat: seat, state: TokenState.active, position: 0)
                : Token(id: j, playerIndex: i, seat: seat)),
        avatarEmoji: cfg['avatar'] as String? ?? '🎮',
        hasCut: false,
        tokensToWin: gameMode == GameMode.quick
            ? AppConstants.quickModeTokensToWin
            : AppConstants.tokensPerPlayer,
      );
    }).toList();

    return GameState(
      players: players,
      phase: GamePhase.rolling,
      gameMode: gameMode,
      turnTimeSeconds: turnTimerSeconds,
      remainingTurnSeconds: turnTimerSeconds,
      customRules: rulesForMode(gameMode, customRules),
      consecutiveSixes: 0, 
    );
  }
}
