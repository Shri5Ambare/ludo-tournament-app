// lib/providers/game_provider.dart
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/game_models.dart';
import '../models/game_options.dart';
import 'settings_provider.dart';
import '../game_engine/challenge.dart';
import '../game_engine/game_engine.dart';
import '../game_engine/match_tally.dart';
import '../ai/ai_engine.dart';
import '../core/constants/app_constants.dart';
import '../core/motion.dart';
import '../services/audio_service.dart';
import 'saved_game_provider.dart';
import '../services/supabase_service.dart';

// ─────────────────────────────────────────────
// Game Provider
// ─────────────────────────────────────────────

final gameProvider = StateNotifierProvider<GameNotifier, GameState?>((ref) {
  return GameNotifier(ref);
});

class GameNotifier extends StateNotifier<GameState?> {
  final Ref _ref;
  Timer? _turnTimer;
  Timer? _aiTimer;
  Timer? _stepTimer; // runs _pendingStep
  Timer? _effectTimer; // landing sounds
  Timer? _gateTimer; // a pawn passing its shut home lane
  void Function()? _pendingStep;

  /// What the people at this phone have done in the current game.
  MatchTally get tally => _tally;
  MatchTally _tally = const MatchTally();

  Map<String, dynamic>? _config; // set for games that can be continued later
  ChallengeDice? _dice; // a challenge's fixed dice
  List<int> _rolls = const [];
  bool _paused = false;
  int? _announced; // whose turn the player has been told about

  AudioService get _audio => _ref.read(audioServiceProvider);
  StreamSubscription? _remoteSub;

  GameNotifier(this._ref) : super(null);

  /// Initialize a new game
  void initGame({
    required List<Map<String, dynamic>> playerConfigs,
    String gameMode = GameMode.classic,
    int turnTimerSeconds = AppConstants.defaultTurnSeconds,
    CustomRules customRules = const CustomRules(),
    bool isOnline = false,
    bool fastBots = false,
    String? roomId,
    int? challengeSeed,
    Map<String, dynamic>? config,
  }) {
    _cancelTimers();
    _remoteSub?.cancel();
    _tally = const MatchTally();
    _config = isOnline ? null : config;
    _dice = challengeSeed == null ? null : ChallengeDice(challengeSeed);
    _rolls = List.filled(playerConfigs.length, 0);
    _paused = false;
    _announced = null;

    final initialState = GameEngine.createInitialState(
      playerConfigs: playerConfigs,
      gameMode: gameMode,
      turnTimerSeconds: turnTimerSeconds,
      customRules: customRules,
    ).copyWith(
      isOnline: isOnline,
      fastBots: fastBots,
      roomId: roomId,
    );
    state = initialState;

    if (isOnline && roomId != null) {
      _remoteSub = _ref.read(supabaseServiceProvider).gameEvents.listen(_handleRemoteEvent);
    }

    _save();
    _announceTurn();
    _startTurnTimer();
    _playForThem();
  }

  /// Carries on with a saved game.
  void restore(SavedGame saved, {bool fastBots = false}) {
    _cancelTimers();
    _remoteSub?.cancel();
    _tally = saved.tally;
    _config = saved.config;
    final seed = saved.config['challengeSeed'] as int?;
    _dice = seed == null ? null : ChallengeDice(seed);
    _rolls = [...saved.rolls];
    _paused = false;
    _announced = null;
    state = saved.game.copyWith(fastBots: fastBots);
    _announceTurn();
    _startTurnTimer();
    _playForThem();
  }

  void _save() {
    final s = state, config = _config;
    if (s == null || config == null) return;
    _ref.read(savedGameProvider.notifier).save(
        SavedGame(config: config, game: s, tally: _tally, rolls: [..._rolls]));
  }

  /// Stops the clock and the bots while nobody is looking at the game.
  void pause() {
    final s = state;
    if (s == null || s.isOnline || _paused) return;
    _settle();
    _paused = true;
    _cancelTimers();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    if (state == null || state!.isFinished) return;
    _startTurnTimer();
    _playForThem();
  }

  /// The next roll of the player on turn.
  int _nextRoll() {
    final dice = _dice;
    final player = state!.currentPlayerIndex;
    return dice == null ? GameEngine.rollDice() : dice.roll(player, _rolls[player]++);
  }

  void _handleRemoteEvent(GameEvent event) {
    if (state == null || !state!.isOnline) return;
    _settle(); // Finish anything still animating before applying the next event
    switch (event.type) {
      case 'roll_dice':
        _beginRoll(event.payload['value'] as int);
        break;
      case 'move_token':
        _move(event.payload['tokenId'] as int);
        break;
      case 'sync_state':
        // Optional: full state resync if drift occurs
        break;
    }
  }

  /// Roll the die for the player on this device.
  void rollDice() {
    final s = state;
    if (s == null || s.isBusy || s.hasRolled || _paused) return;
    if (s.phase != GamePhase.rolling || s.currentPlayer.isAI) return;

    final value = _nextRoll();
    if (s.isOnline) {
      _ref.read(supabaseServiceProvider).broadcastEvent(GameEvent(
        type: 'roll_dice',
        playerId: '${s.currentPlayerIndex}',
        payload: {'value': value, 'playerIndex': s.currentPlayerIndex},
      ));
    }
    _beginRoll(value);
  }

  /// Move the pawn the player tapped.
  void selectToken(int tokenId) {
    final s = state;
    if (s == null || s.isBusy || _paused || s.phase != GamePhase.moving) return;
    if (!s.movableTokenIds.contains(tokenId) || s.currentPlayer.isAI) return;

    if (s.isOnline) {
      _ref.read(supabaseServiceProvider).broadcastEvent(GameEvent(
        type: 'move_token',
        playerId: '${s.currentPlayerIndex}',
        payload: {'tokenId': tokenId, 'playerIndex': s.currentPlayerIndex},
      ));
    }
    _move(tokenId);
  }

  /// Leave the game
  void resetGame() {
    _cancelTimers();
    state = null;
  }

  void setFastBots(bool fast) => state = state?.copyWith(fastBots: fast);

  /// Once only bots are left, settles their places straight away.
  void skipToResult() {
    final s = state;
    if (s == null || !s.onlyBotsLeft) return;
    _cancelTimers();
    state = GameEngine.playOut(s).copyWith(isRolling: false, isMoving: false);
    _nextStep();
  }

  // ── Turn pacing ───────────────────────────────────────────────────────────
  // Each step shows on the board before the next one starts:
  // die tumbles -> value can be read -> pawns hop -> next turn.

  void _beginRoll(int value) {
    final s = state;
    if (s == null) return;
    _cancelTimers();
    final pace = Motion.paceOf(s);
    final felt = !s.currentPlayer.isAI;
    final thrown = felt &&
        !s.isOnline &&
        _ref.read(settingsProvider).rollStyle == RollStyle.swipe;
    final tumble = thrown ? Motion.throwDie : Motion.roll * pace;
    if (thrown) {
      _audio.playDiceThrow();
    } else {
      _audio.playDiceRoll(fast: pace < 1, felt: felt);
    }
    _tally += MatchTally.ofRoll(s.currentPlayer, value);
    final hasMove = !GameEngine.losesTurn(s, value) &&
        GameEngine.getMovableTokens(s, s.currentPlayer, value).isNotEmpty;
    state = s.copyWith(isRolling: true, isThrown: thrown, lastDiceValue: value);
    if (felt) {
      _effectTimer = Timer(tumble, () {
        if (!hasMove) {
          _audio.playNoMove();
        } else if (value == 6) {
          _audio.playSix();
        } else {
          _audio.playDieLanded();
        }
      });
    }
    _after(
        tumble + (hasMove ? Motion.readRoll : Motion.readNoMove) * pace,
        () {
      final rolled = state!.copyWith(isRolling: false);
      _commit(rolled, GameEngine.applyDiceRoll(rolled, value));
    });
  }

  void _move(int tokenId) {
    final s = state;
    if (s == null) return;
    _cancelTimers();
    _commit(s, GameEngine.moveToken(s, tokenId));
  }

  void _commit(GameState before, GameState after) {
    _tally += MatchTally.ofMove(before, after);
    final motions = Motion.between(before, after);
    if (motions.isEmpty) {
      state = after;
      _nextStep();
      return;
    }
    final hops = motions.where((m) => m.hops);
    final felt = !before.currentPlayer.isAI;
    if (hops.isNotEmpty) {
      final move = hops.first;
      if (move.steps.first == -1) {
        _audio.playPawnOut(felt: felt);
      } else {
        _audio.playHops(move.steps.length - 1, fast: move.pace < 1, felt: felt);
      }
    }
    state = after.copyWith(isMoving: true, moverIndex: before.currentPlayerIndex);
    final landing = hops.isEmpty ? Duration.zero : hops.first.length;
    _effectTimer = Timer(landing, () {
      final cut = motions.where((m) => !m.hops);
      if (cut.isNotEmpty) {
        _audio.playTokenCut(
            felt: felt || cut.any((m) => !after.players[m.playerIndex].isAI));
      } else if (_finishedPawns(after) > _finishedPawns(before)) {
        _audio.playTokenHome(felt: felt);
      }
    });
    final mover = before.currentPlayerIndex;
    final wasShut = GameEngine.homeClosed(before.players[mover], before.customRules);
    final opens = wasShut && !GameEngine.homeClosed(after.players[mover], after.customRules);
    final passes = wasShut ? Motion.passesGate(motions) : null;
    if (passes != null) {
      _gateTimer = Timer(passes, () => _audio.playGateShut(felt: felt));
    }
    _after(Motion.total(motions), () {
      if (opens) _audio.playGateOpen(felt: felt);
      state = state!.copyWith(isMoving: false);
      _nextStep();
    });
  }

  static int _finishedPawns(GameState s) =>
      s.players.fold(0, (n, p) => n + p.finishedTokenCount);

  void _nextStep() {
    final s = state;
    if (s == null) return;
    if (s.isFinished) {
      _cancelTimers();
      if (_config != null) _ref.read(savedGameProvider.notifier).clear();
      // Alone against bots, somebody else's win gets a quieter ending
      final people = s.players.where((p) => !p.isAI).toList();
      if (people.length == 1 && people.first.rank != 1) {
        _audio.playGameEnd();
      } else {
        _audio.playWin();
      }
      return;
    }
    state = s.copyWith(remainingTurnSeconds: s.turnTimeSeconds);
    _save();
    _announceTurn();
    _startTurnTimer();
    _playForThem();
  }

  /// Tells a person that it is their turn, but not again for an extra roll.
  void _announceTurn() {
    final s = state!;
    if (s.isFinished || s.currentPlayerIndex == _announced) return;
    _announced = s.currentPlayerIndex;
    if (!s.currentPlayer.isAI) _audio.playYourTurn();
  }

  void _after(Duration delay, void Function() step) {
    _pendingStep = step;
    _stepTimer = Timer(delay, _runPendingStep);
  }

  void _runPendingStep() {
    final step = _pendingStep;
    _pendingStep = null;
    _stepTimer?.cancel();
    if (state != null) step?.call();
  }

  void _settle() {
    while (_pendingStep != null) {
      _runPendingStep();
    }
  }

  void _startTurnTimer() {
    _turnTimer?.cancel();
    if (_paused) return;
    _turnTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final s = state;
      if (s == null || s.isFinished) {
        timer.cancel();
      } else if (s.remainingTurnSeconds > 1) {
        final left = s.remainingTurnSeconds - 1;
        state = s.copyWith(remainingTurnSeconds: left);
        if (left <= 5 && !s.currentPlayer.isAI) _audio.playClock();
      } else {
        // Out of time: play on the player's behalf
        timer.cancel();
        if (!s.hasRolled) {
          _beginRoll(_nextRoll());
        } else if (s.movableTokenIds.isNotEmpty) {
          _move(s.movableTokenIds.first);
        }
      }
    });
  }

  /// Bots play their own turns, and people can have the die rolled for them.
  void _playForThem() {
    final s = state;
    if (s == null || s.isFinished || _paused) return;
    _aiTimer?.cancel();
    if (!s.currentPlayer.isAI) {
      if (s.hasRolled ||
          s.isOnline ||
          _ref.read(settingsProvider).rollStyle != RollStyle.auto) {
        return;
      }
      _aiTimer = Timer(Motion.autoRollWaits, rollDice);
      return;
    }
    _aiTimer = Timer(Motion.botThinks * Motion.paceOf(s), () {
      final s = state;
      if (s == null || s.isFinished || !s.currentPlayer.isAI) return;
      if (!s.hasRolled) {
        _beginRoll(_nextRoll());
      } else if (s.movableTokenIds.isNotEmpty) {
        _move(AIEngine.chooseToken(
          player: s.currentPlayer,
          movableTokenIds: s.movableTokenIds,
          allPlayers: s.players,
          diceValue: s.diceValue,
          difficulty: s.currentPlayer.aiDifficulty,
          rules: s.customRules,
        ));
      }
    });
  }

  void _cancelTimers() {
    _turnTimer?.cancel();
    _aiTimer?.cancel();
    _stepTimer?.cancel();
    _effectTimer?.cancel();
    _gateTimer?.cancel();
    _pendingStep = null;
  }

  @override
  void dispose() {
    _cancelTimers();
    _remoteSub?.cancel();
    super.dispose();
  }
}
