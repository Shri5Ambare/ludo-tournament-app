// lib/models/game_models.dart
import 'package:flutter/material.dart';
import 'package:equatable/equatable.dart';
import '../core/constants/board_paths.dart';
import '../core/constants/app_constants.dart';

// ─────────────────────────────────────────────
// Custom Rules
// ─────────────────────────────────────────────

class CustomRules extends Equatable {
  /// 6 also gives another turn (default: on)
  final bool sixGivesExtraTurn;

  /// 6 also brings a coin out from home (default: on)
  final bool sixBringsCoinOut;

  /// Show safe cells / stars on board (default: on)
  final bool safeZonesEnabled;

  /// 3 consecutive rolls of 1 sends one of YOUR OWN coins back to home (default: off)
  final bool tripleOneKillsOwn;

  /// Skip a turn on 3 consecutive rolls of 1 (default: off)
  final bool tripleOneSkipsTurn;

  /// 3 consecutive rolls of 6 brings a coin out (works alongside sixBringsCoinOut, default: off)
  final bool tripleSixBringsCoinOut;

  /// The third 6 in a row can't be used, and the turn passes (default: on)
  final bool tripleSixForfeit;

  /// Gains another turn on cutting an opponent's coin (default: on)
  final bool cutGrantsExtraTurn;

  /// Gains another turn when a coin reaches home (default: on)
  final bool homeGrantsExtraTurn;

  /// Must cut a coin (if possible) before entering home lane (default: optional)
  final bool mustCutToEnterHomeLane;

  /// Must cut the opponent's coin if it is cuttable (i.e. forced cut) (default: optional)
  final bool mustCutIfCuttable;

  /// 1 brings a coin out from home (default: off)
  final bool oneBringsCoinOut;

  /// Any number brings a coin out (default: off)
  final bool anyBringsCoinOut;

  /// Coins each player already has out when the game starts (default: 0)
  final int startPawnsOut;

  /// 1 also gives another turn (default: off)
  final bool oneGivesExtraTurn;

  /// Coins can be cut at all (default: on)
  final bool cutsEnabled;

  /// Two coins of one player on the same square can't be cut (default: off)
  final bool pairsAreSafe;

  /// Two coins of one player on the same square can't be passed, landed on or cut (default: off)
  final bool pairsBlock;

  /// Home needs the exact number; when off, a higher one will do (default: on)
  final bool exactHome;

  /// The game stops at the first winner; the rest are placed by how far they got (default: off)
  final bool endAtFirstWin;

  const CustomRules({
    this.sixGivesExtraTurn = true,
    this.sixBringsCoinOut = true,
    this.safeZonesEnabled = true,
    this.tripleOneKillsOwn = false,
    this.tripleOneSkipsTurn = false,
    this.tripleSixBringsCoinOut = false,
    this.tripleSixForfeit = true,
    this.cutGrantsExtraTurn = true,
    this.homeGrantsExtraTurn = true,
    this.mustCutToEnterHomeLane = false,
    this.mustCutIfCuttable = false,
    this.oneBringsCoinOut = false,
    this.anyBringsCoinOut = false,
    this.startPawnsOut = 0,
    this.oneGivesExtraTurn = false,
    this.cutsEnabled = true,
    this.pairsAreSafe = false,
    this.pairsBlock = false,
    this.exactHome = true,
    this.endAtFirstWin = false,
  });

  // ── Backwards-compat helpers ─────────────────────────────────────────────
  /// Legacy: requireSixToStart → sixBringsCoinOut
  bool get requireSixToStart => sixBringsCoinOut;

  Map<String, dynamic> toJson() => {
    'sixGivesExtraTurn': sixGivesExtraTurn,
    'sixBringsCoinOut': sixBringsCoinOut,
    'safeZonesEnabled': safeZonesEnabled,
    'tripleOneKillsOwn': tripleOneKillsOwn,
    'tripleOneSkipsTurn': tripleOneSkipsTurn,
    'tripleSixBringsCoinOut': tripleSixBringsCoinOut,
    'tripleSixForfeit': tripleSixForfeit,
    'cutGrantsExtraTurn': cutGrantsExtraTurn,
    'homeGrantsExtraTurn': homeGrantsExtraTurn,
    'mustCutToEnterHomeLane': mustCutToEnterHomeLane,
    'mustCutIfCuttable': mustCutIfCuttable,
    'oneBringsCoinOut': oneBringsCoinOut,
    'anyBringsCoinOut': anyBringsCoinOut,
    'startPawnsOut': startPawnsOut,
    'oneGivesExtraTurn': oneGivesExtraTurn,
    'cutsEnabled': cutsEnabled,
    'pairsAreSafe': pairsAreSafe,
    'pairsBlock': pairsBlock,
    'exactHome': exactHome,
    'endAtFirstWin': endAtFirstWin,
  };

  /// Reads saved rules. A rule missing from an old save gets the value it had
  /// then, so a game in progress doesn't change.
  factory CustomRules.fromJson(Map<String, dynamic> json) => CustomRules(
    sixGivesExtraTurn: json['sixGivesExtraTurn'] ?? true,
    sixBringsCoinOut: json['sixBringsCoinOut'] ?? json['requireSixToStart'] ?? true,
    safeZonesEnabled: json['safeZonesEnabled'] ?? true,
    tripleOneKillsOwn: json['tripleOneKillsOwn'] ?? true,
    tripleOneSkipsTurn: json['tripleOneSkipsTurn'] ?? true,
    tripleSixBringsCoinOut: json['tripleSixBringsCoinOut'] ?? true,
    tripleSixForfeit: json['tripleSixForfeit'] ?? false,
    cutGrantsExtraTurn: json['cutGrantsExtraTurn'] ?? true,
    homeGrantsExtraTurn: json['homeGrantsExtraTurn'] ?? true,
    mustCutToEnterHomeLane: json['mustCutToEnterHomeLane'] ?? false,
    mustCutIfCuttable: json['mustCutIfCuttable'] ?? false,
    oneBringsCoinOut: json['oneBringsCoinOut'] ?? true,
    anyBringsCoinOut: json['anyBringsCoinOut'] ?? false,
    startPawnsOut: json['startPawnsOut'] ?? 0,
    oneGivesExtraTurn: json['oneGivesExtraTurn'] ?? false,
    cutsEnabled: json['cutsEnabled'] ?? true,
    pairsAreSafe: json['pairsAreSafe'] ?? false,
    pairsBlock: json['pairsBlock'] ?? false,
    exactHome: json['exactHome'] ?? true,
    endAtFirstWin: json['endAtFirstWin'] ?? false,
  );

  CustomRules copyWith({
    bool? sixGivesExtraTurn,
    bool? sixBringsCoinOut,
    bool? safeZonesEnabled,
    bool? tripleOneKillsOwn,
    bool? tripleOneSkipsTurn,
    bool? tripleSixBringsCoinOut,
    bool? tripleSixForfeit,
    bool? cutGrantsExtraTurn,
    bool? homeGrantsExtraTurn,
    bool? mustCutToEnterHomeLane,
    bool? mustCutIfCuttable,
    bool? oneBringsCoinOut,
    bool? anyBringsCoinOut,
    int? startPawnsOut,
    bool? oneGivesExtraTurn,
    bool? cutsEnabled,
    bool? pairsAreSafe,
    bool? pairsBlock,
    bool? exactHome,
    bool? endAtFirstWin,
  }) {
    return CustomRules(
      sixGivesExtraTurn: sixGivesExtraTurn ?? this.sixGivesExtraTurn,
      sixBringsCoinOut: sixBringsCoinOut ?? this.sixBringsCoinOut,
      safeZonesEnabled: safeZonesEnabled ?? this.safeZonesEnabled,
      tripleOneKillsOwn: tripleOneKillsOwn ?? this.tripleOneKillsOwn,
      tripleOneSkipsTurn: tripleOneSkipsTurn ?? this.tripleOneSkipsTurn,
      tripleSixBringsCoinOut: tripleSixBringsCoinOut ?? this.tripleSixBringsCoinOut,
      tripleSixForfeit: tripleSixForfeit ?? this.tripleSixForfeit,
      cutGrantsExtraTurn: cutGrantsExtraTurn ?? this.cutGrantsExtraTurn,
      homeGrantsExtraTurn: homeGrantsExtraTurn ?? this.homeGrantsExtraTurn,
      mustCutToEnterHomeLane: mustCutToEnterHomeLane ?? this.mustCutToEnterHomeLane,
      mustCutIfCuttable: mustCutIfCuttable ?? this.mustCutIfCuttable,
      oneBringsCoinOut: oneBringsCoinOut ?? this.oneBringsCoinOut,
      anyBringsCoinOut: anyBringsCoinOut ?? this.anyBringsCoinOut,
      startPawnsOut: startPawnsOut ?? this.startPawnsOut,
      oneGivesExtraTurn: oneGivesExtraTurn ?? this.oneGivesExtraTurn,
      cutsEnabled: cutsEnabled ?? this.cutsEnabled,
      pairsAreSafe: pairsAreSafe ?? this.pairsAreSafe,
      pairsBlock: pairsBlock ?? this.pairsBlock,
      exactHome: exactHome ?? this.exactHome,
      endAtFirstWin: endAtFirstWin ?? this.endAtFirstWin,
    );
  }

  @override
  List<Object?> get props => [
    sixGivesExtraTurn,
    sixBringsCoinOut,
    safeZonesEnabled,
    tripleOneKillsOwn,
    tripleOneSkipsTurn,
    tripleSixBringsCoinOut,
    tripleSixForfeit,
    cutGrantsExtraTurn,
    homeGrantsExtraTurn,
    mustCutToEnterHomeLane,
    mustCutIfCuttable,
    oneBringsCoinOut,
    anyBringsCoinOut,
    startPawnsOut,
    oneGivesExtraTurn,
    cutsEnabled,
    pairsAreSafe,
    pairsBlock,
    exactHome,
    endAtFirstWin,
  ];
}

// ─────────────────────────────────────────────
// Token State
// ─────────────────────────────────────────────

enum TokenState { home, active, safe, finished }

class Token extends Equatable {
  final int id;           // 0-3
  final int playerIndex;  // 0-3
  final int seat;         // side of the board, see Player.seat
  final TokenState state;
  final int position;     // -1=home, see BoardPaths for the step layout, 58=finished

  const Token({
    required this.id,
    required this.playerIndex,
    this.state = TokenState.home,
    this.position = -1,
    int? seat,
  }) : seat = seat ?? playerIndex;

  bool get isAtHome => state == TokenState.home;
  bool get isFinished => state == TokenState.finished;
  bool get isActive => state == TokenState.active || state == TokenState.safe;

  bool get isSafe {
    if (isAtHome || isFinished) return true;
    return BoardPaths.isSafePosition(seat, position);
  }

  Token copyWith({
    TokenState? state,
    int? position,
  }) {
    return Token(
      id: id,
      playerIndex: playerIndex,
      seat: seat,
      state: state ?? this.state,
      position: position ?? this.position,
    );
  }

  /// Get the pixel grid coordinates of this token
  List<int> get boardCell {
    if (isAtHome) return BoardPaths.homeYards[seat]![id % 4];
    if (isFinished) return BoardPaths.centerCell;
    if (position < BoardPaths.homeLaneStart) {
      return BoardPaths.getMainPathCell(seat, position);
    } else {
      return BoardPaths.getHomeColumnCell(seat, position - BoardPaths.homeLaneStart);
    }
  }

  @override
  List<Object?> get props => [id, playerIndex, seat, state, position];
}

// ─────────────────────────────────────────────
// Player Model
// ─────────────────────────────────────────────

enum PlayerType { human, ai, remote }

class Player extends Equatable {
  final int index;         // turn order
  final int seat;          // side of the board and colour; two players sit opposite
  final String name;
  final PlayerType type;
  final String aiDifficulty;
  final List<Token> tokens;
  final int rank;          // 0=not finished, 1=1st, 2=2nd etc.
  final int score;
  final String avatarEmoji;
  final bool hasCut;
  final int tokensToWin;     // tokens that must reach home (fewer in Quick mode)
  final int consecutiveOnes; // 1s rolled in a row by this player

  const Player({
    required this.index,
    required this.name,
    this.type = PlayerType.human,
    this.aiDifficulty = AIDifficulty.medium,
    required this.tokens,
    this.rank = 0,
    this.score = 0,
    this.avatarEmoji = '🎮',
    this.hasCut = false,
    this.tokensToWin = AppConstants.tokensPerPlayer,
    this.consecutiveOnes = 0,
    int? seat,
  }) : seat = seat ?? index;

  Color get color => BoardPaths.playerColors[seat];
  String get colorName => BoardPaths.playerColorNames[seat];
  bool get isAI => type == PlayerType.ai;
  bool get hasFinished => rank > 0;

  int get finishedTokenCount =>
      tokens.where((t) => t.isFinished).length;

  bool get hasWon => finishedTokenCount >= tokensToWin;

  List<Token> get activeTokens =>
      tokens.where((t) => t.isActive).toList();

  List<Token> get homeTokens =>
      tokens.where((t) => t.isAtHome).toList();

  Player copyWith({
    String? name,
    PlayerType? type,
    List<Token>? tokens,
    int? rank,
    int? score,
    bool? hasCut,
    int? consecutiveOnes,
  }) {
    return Player(
      index: index,
      seat: seat,
      name: name ?? this.name,
      type: type ?? this.type,
      aiDifficulty: aiDifficulty,
      tokens: tokens ?? this.tokens,
      rank: rank ?? this.rank,
      score: score ?? this.score,
      avatarEmoji: avatarEmoji,
      hasCut: hasCut ?? this.hasCut,
      tokensToWin: tokensToWin,
      consecutiveOnes: consecutiveOnes ?? this.consecutiveOnes,
    );
  }

  @override
  List<Object?> get props => [index, seat, name, type, tokens, rank, score, hasCut, tokensToWin, consecutiveOnes];
}

// ─────────────────────────────────────────────
// Game State
// ─────────────────────────────────────────────

enum GamePhase { waiting, rolling, moving, finished }
enum GameResult { ongoing, playerWon }

class GameState extends Equatable {
  final List<Player> players;
  final int currentPlayerIndex;
  final int diceValue;
  final bool hasRolled;
  final GamePhase phase;
  final List<int> movableTokenIds; // token IDs that can be moved
  final int consecutiveSixes;
  final int lastDiceValue; // most recent roll, kept for display after the turn moves on
  final List<String> eventLog;
  final int? winnerId;
  final String gameMode;
  final int turnTimeSeconds;
  final int remainingTurnSeconds;
  final bool fastBots;  // bot turns run at Motion.fastPace
  final bool isRolling; // the die is tumbling
  final bool isThrown; // the last roll was thrown across the board
  final bool isMoving;  // pawns are travelling
  final int moverIndex; // whose pawns are travelling
  final CustomRules customRules;
  final bool isOnline;
  final String? roomId;

  const GameState({
    required this.players,
    this.currentPlayerIndex = 0,
    this.diceValue = 0,
    this.hasRolled = false,
    this.phase = GamePhase.waiting,
    this.movableTokenIds = const [],
    this.consecutiveSixes = 0,
    this.lastDiceValue = 0,
    this.eventLog = const [],
    this.winnerId,
    this.gameMode = GameMode.classic,
    this.turnTimeSeconds = AppConstants.defaultTurnSeconds,
    this.remainingTurnSeconds = AppConstants.defaultTurnSeconds,
    this.fastBots = false,
    this.isRolling = false,
    this.isThrown = false,
    this.isMoving = false,
    this.moverIndex = 0,
    this.customRules = const CustomRules(),
    this.isOnline = false,
    this.roomId,
  });

  Player get currentPlayer => players[currentPlayerIndex];

  /// Who the table shows as playing. The rules pass the turn on at once, but a
  /// player keeps it until their pawn has landed.
  Player get shownPlayer => players[isMoving ? moverIndex : currentPlayerIndex];
  bool get isFinished => phase == GamePhase.finished;
  bool get isBusy => isRolling || isMoving;

  /// Everyone at this phone has finished and only bots are still playing.
  bool get onlyBotsLeft =>
      !isOnline &&
      !isFinished &&
      players.any((p) => !p.isAI) &&
      players.every((p) => p.isAI || p.hasFinished);

  List<Player> get rankedPlayers {
    final finished = players.where((p) => p.hasFinished || p.rank > 0).toList()
      ..sort((a, b) => a.rank.compareTo(b.rank));
    final unfinished = players.where((p) => !p.hasFinished && p.rank == 0).toList();
    return [...finished, ...unfinished];
  }

  GameState copyWith({
    List<Player>? players,
    int? currentPlayerIndex,
    int? diceValue,
    bool? hasRolled,
    GamePhase? phase,
    List<int>? movableTokenIds,
    int? consecutiveSixes,
    int? lastDiceValue,
    List<String>? eventLog,
    int? winnerId,
    int? remainingTurnSeconds,
    bool? fastBots,
    bool? isRolling,
    bool? isThrown,
    bool? isMoving,
    int? moverIndex,
    CustomRules? customRules,
    bool? isOnline,
    String? roomId,
  }) {
    return GameState(
      players: players ?? this.players,
      currentPlayerIndex: currentPlayerIndex ?? this.currentPlayerIndex,
      diceValue: diceValue ?? this.diceValue,
      hasRolled: hasRolled ?? this.hasRolled,
      phase: phase ?? this.phase,
      movableTokenIds: movableTokenIds ?? this.movableTokenIds,
      consecutiveSixes: consecutiveSixes ?? this.consecutiveSixes,
      lastDiceValue: lastDiceValue ?? this.lastDiceValue,
      eventLog: eventLog ?? this.eventLog,
      winnerId: winnerId ?? this.winnerId,
      gameMode: gameMode,
      turnTimeSeconds: turnTimeSeconds,
      remainingTurnSeconds: remainingTurnSeconds ?? this.remainingTurnSeconds,
      fastBots: fastBots ?? this.fastBots,
      isRolling: isRolling ?? this.isRolling,
      isThrown: isThrown ?? this.isThrown,
      isMoving: isMoving ?? this.isMoving,
      moverIndex: moverIndex ?? this.moverIndex,
      customRules: customRules ?? this.customRules,
      isOnline: isOnline ?? this.isOnline,
      roomId: roomId ?? this.roomId,
    );
  }

  @override
  List<Object?> get props => [
        players, currentPlayerIndex, diceValue, hasRolled,
        phase, movableTokenIds, consecutiveSixes, lastDiceValue, winnerId,
        customRules, fastBots, isRolling, isMoving,
      ];
}
