// lib/screens/game/game_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shake/shake.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../game_engine/challenge.dart';
import '../../game_engine/game_engine.dart';
import '../../models/game_models.dart';
import '../../models/game_options.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/cup_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/missions_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/saved_game_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tournament_provider.dart';
import '../../services/stats_service.dart';
import '../../widgets/board/ludo_board_widget.dart';
import '../../widgets/common/game_chat_widget.dart';
import '../../widgets/game/player_plate.dart';
import '../../widgets/game/thrown_die.dart';
import '../../widgets/setup/roll_style_choice.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/tap.dart';

class GameScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> config;
  const GameScreen({super.key, required this.config});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _started = false; // false while the provider still holds the last game
  bool _navigated = false;
  bool _asking = false; // the leave question or the settings are open
  final _tableKey = GlobalKey();
  final _boardKey = GlobalKey();
  final _dieKeys = List.generate(4, (_) => GlobalKey());
  DieFlight? _flight;
  GameState? _landed; // the table before the pawns now travelling set off
  Offset _swipe = Offset.zero;
  ShakeDetector? _shakeDetector;
  late final AppLifecycleListener _lifecycle;

  /// The set-up without the marks that belong to one opening of the screen.
  late final Map<String, dynamic> _config = {...widget.config}..remove('resume');

  int get _localIndex => widget.config['localPlayerIndex'] as int? ?? 0;
  int? get _groupIndex => widget.config['tournamentGroupIndex'] as int?;
  bool get _isFinals => widget.config['isFinals'] as bool? ?? false;
  bool get _isTournament => _groupIndex != null || _isFinals;
  bool get _isChallenge => widget.config['isChallenge'] as bool? ?? false;
  bool get _isCup => widget.config['isCup'] as bool? ?? false;

  @override
  void initState() {
    super.initState();
    // A phone call or another app stops the clock
    _lifecycle = AppLifecycleListener(
      onHide: () => ref.read(gameProvider.notifier).pause(),
      onShow: () {
        if (!_asking) ref.read(gameProvider.notifier).resume();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatProvider.notifier).clear();
      final configs =
          (widget.config['playerConfigs'] ?? widget.config['players']) as List?;
      _started = true;
      final fastBots = ref.read(settingsProvider).fastBots;
      final saved = ref.read(savedGameProvider);
      if (widget.config['resume'] == true && saved != null) {
        if (_isCup) ref.read(cupProvider.notifier).carryOn(saved.key);
        ref.read(gameProvider.notifier).restore(saved, fastBots: fastBots);
        _listenForShakes();
        return;
      }
      ref.read(gameProvider.notifier).initGame(
            playerConfigs: configs
                    ?.map((e) => Map<String, dynamic>.from(e as Map))
                    .toList() ??
                [
                  {'name': tr(ProfileNotifier.noName), 'type': PlayerType.human},
                  {'name': tr('Bot {n}', const {'n': 1}), 'type': PlayerType.ai},
                ],
            gameMode: widget.config['gameMode'] as String? ?? GameMode.classic,
            turnTimerSeconds: widget.config['turnTimerSeconds'] as int? ?? 30,
            customRules: widget.config['customRules'] as CustomRules? ??
                const CustomRules(),
            isOnline: widget.config['isOnline'] as bool? ?? false,
            fastBots: fastBots,
            roomId: widget.config['roomId'] as String?,
            challengeSeed: widget.config['challengeSeed'] as int?,
            config: _config,
          );
      _listenForShakes();
    });
  }

  void _listenForShakes() => _shakeDetector = ShakeDetector.autoStart(
        onPhoneShake: (_) {
          if (mounted && !_navigated) ref.read(gameProvider.notifier).rollDice();
        },
      );

  @override
  void dispose() {
    _lifecycle.dispose();
    _shakeDetector?.stopListening();
    super.dispose();
  }

  Future<void> _finish(GameState s) async {
    final winner = s.rankedPlayers.first;
    final notifier = ref.read(tournamentProvider.notifier);
    if (_isFinals) {
      notifier.completeFinals(winner.name);
    } else if (_groupIndex != null) {
      notifier.completeGroupGame(_groupIndex!, winner.name);
    }

    // Against bots there is one person to credit; pass and play has no owner
    final humans = s.players.where((p) => p.type == PlayerType.human).toList();
    final counts = humans.length == 1;
    final won = counts && humans.first.index == winner.index;
    var missions = const <MissionProgress>[];
    if (counts) {
      ref.read(profileProvider.notifier).recordGame(won: won);
      missions = ref.read(missionsProvider.notifier).record(MatchReport(
            tally: ref.read(gameProvider.notifier).tally,
            place: humans.first.rank,
            players: s.players.length,
            gameMode: s.gameMode,
          ));
      if (won && _isFinals) {
        ref.read(profileProvider.notifier).recordTournamentWin();
      }
    }

    final cup =
        _isCup ? ref.read(cupProvider.notifier).finish(humans.first.rank) : null;

    final challenge = _isChallenge
        ? ref.read(challengesProvider.notifier).finish(
            widget.config['matchKey'] as String?, squaresAhead(s, humans.first.index))
        : null;
    final settings = ref.read(settingsProvider.notifier);
    final stats = ref.read(statsProvider);
    stats.log('game_finished', {
      'kind': _isCup
          ? 'cup'
          : _isChallenge
          ? 'challenge'
          : _isTournament
              ? 'tournament'
              : counts
                  ? 'bots'
                  : 'pass_and_play',
      'mode': s.gameMode,
      'players': s.players.length,
      if (counts) 'place': humans.first.rank,
    });
    for (final m in missions.where((m) => m.done)) {
      stats.log('mission_done', {'mission': m.mission.id});
    }
    if (cup != null) {
      stats.log('cup_match', {'round': cup.round.name, 'through': cup.through ? 'yes' : 'no'});
    }

    // Let players see the final move before leaving the board
    await Future.delayed(const Duration(milliseconds: 1500));
    settings.endTrials(boardWasShown: widget.config['boardId'] == null);
    if (!mounted) return;

    context.pushReplacement('/result', extra: {
      'players': [
        for (final p in s.rankedPlayers)
          {'name': p.name, 'rank': p.rank, 'color': p.seat}
      ],
      'isTournamentGame': _isTournament,
      'tournamentGroupIndex': _groupIndex,
      'isFinals': _isFinals,
      'coins': won ? ProfileNotifier.winCoins : 0,
      'adCoins': !counts
          ? 0
          : won
              ? ProfileNotifier.winCoins
              : ProfileNotifier.lossAdCoins,
      'gameConfig': _config,
      'challenge': challenge?.matchKey,
      'missions': missions,
      'missionBonus': missions.any((m) => m.done) && ref.read(missionsProvider).allDone,
      'cup': cup,
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameProvider, (before, now) {
      if (now != null && now.isRolling && now.isThrown && !(before?.isRolling ?? false)) {
        _throwDie(now);
      }
    });
    final s = ref.watch(gameProvider);
    if (s == null || !_started) {
      return const Scaffold(backgroundColor: AppColors.table);
    }
    if (!s.isMoving) _landed = s;
    if (s.isFinished && !s.isBusy && !_navigated) {
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _finish(s);
      });
    }

    final bottomLeft = s.players[_localIndex.clamp(0, s.players.length - 1)].seat;
    Player? inCorner(int corner) {
      for (final p in s.players) {
        if (BoardGeometry.cornerOf(p.seat, bottomLeftSeat: bottomLeft) == corner) {
          return p;
        }
      }
      return null;
    }

    Widget plates(int left, int right) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: LayoutBuilder(builder: (context, box) {
            // The plate holding the die needs more room for the name
            final room = box.maxWidth - 10;
            bool active(int corner) =>
                !_over(s) && inCorner(corner)?.index == s.shownPlayer.index;
            double width(int corner, int other) =>
                room * (active(corner) ? .6 : active(other) ? .4 : .5);
            Widget sized(int corner, int other, bool mirrored) => SizedBox(
                  width: width(corner, other),
                  child: _plate(s, inCorner(corner), mirrored: mirrored),
                );
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [sized(left, right, false), sized(right, left, true)],
            );
          }),
        );

    return PopScope(
      // The system back button must go through the exit dialog too, otherwise
      // the game keeps running in the background.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !s.isFinished) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: AppColors.table,
        body: SafeArea(
          child: Stack(key: _tableKey, children: [
            Column(children: [
              _topBar(s),
              Expanded(
                child: LayoutBuilder(
                  // On a sideways tablet the height decides the board's size
                  builder: (context, box) => Center(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: box.maxWidth > box.maxHeight
                              ? (box.maxHeight - 290).clamp(280, 560).toDouble()
                              : 560),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        plates(0, 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 14, 6, 18),
                          child: LudoBoardWidget(
                              key: _boardKey,
                              gameState: s,
                              bottomLeftSeat: bottomLeft,
                              boardId: widget.config['boardId'] as String?),
                        ),
                        plates(3, 2),
                        const SizedBox(height: 14),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true, // the plate is the labelled button
                          onTap: ref.read(gameProvider.notifier).rollDice,
                          child: _prompt(s),
                        ),
                        if (s.onlyBotsLeft && !s.isMoving)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(48, 0, 48, 12),
                            child: BlockButton.text('See results',
                                onPressed:
                                    ref.read(gameProvider.notifier).skipToResult),
                          ),
                      ]),
                    ),
                  ),
                )),
              ),
            ]),
            if (_flight case final flight?)
              Positioned.fill(
                child: ThrownDie(
                    key: ObjectKey(flight),
                    flight: flight,
                    onDone: () => setState(() => _flight = null)),
              ),
            if (ref.watch(chatProvider.select((c) => c.isOpen)))
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: GameChatPanel(
                  localPlayerName: widget.config['localPlayerName'] as String? ??
                      s.players.first.name,
                  localPlayerIndex: _localIndex,
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _topBar(GameState s) {
    final soundOn = ref.watch(settingsProvider.select((v) => v.soundEnabled));
    final title = _isCup || _isChallenge
        ? tr(widget.config['title'] as String)
        : _isFinals
            ? tr('Final')
            : _groupIndex != null
                ? tr('Group {letter}', {'letter': groupLetter(_groupIndex!)})
                : switch (s.gameMode) {
                    GameMode.quick => tr('Quick game'),
                    GameMode.master => tr('Master game'),
                    _ => tr('Classic game'),
                  };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(children: [
        IconButton(
          tooltip: tr('Leave game'),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.cotton,
          onPressed: withTap(context, _confirmExit),
        ),
        Expanded(
          child: Text(title,
              textAlign: TextAlign.center,
              style: AppType.display(fontSize: 22, color: AppColors.cotton)),
        ),
        if (s.isOnline) const ChatFab(),
        if (!s.isOnline)
          IconButton(
            tooltip: tr('Die and bot speed'),
            icon: const Icon(Icons.tune_rounded),
            color: AppColors.cotton,
            onPressed: s.isFinished ? null : withTap(context, _changeSettings),
          ),
        IconButton(
          tooltip: tr(soundOn ? 'Turn sound off' : 'Turn sound on'),
          icon: Icon(soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          color: AppColors.cotton,
          onPressed: () {
            ref.read(settingsProvider.notifier).toggleSound();
            feelOf(context).playTap(); // after the change, so turning it on is heard
          },
        ),
      ]),
    );
  }

  /// Won for everyone to see: the last pawn has reached home.
  static bool _over(GameState s) => s.isFinished && !s.isMoving;

  Widget _plate(GameState s, Player? player, {required bool mirrored}) {
    if (player == null) return const SizedBox(height: PlayerPlate.height);
    // Places and pawns home change when the pawn lands, not when it sets off
    final p = s.isMoving ? _landed?.players[player.index] ?? player : player;
    final active = p.index == s.shownPlayer.index && !_over(s);
    final canRoll = active &&
        !s.isBusy &&
        !s.hasRolled &&
        !p.isAI &&
        s.phase == GamePhase.rolling;
    return PlayerPlate(
      player: p,
      active: active,
      mirrored: mirrored,
      dieValue: s.lastDiceValue,
      rolling: s.isRolling,
      pace: Motion.paceOf(s),
      timeLeft: active && !s.isBusy && !p.isAI
          ? s.remainingTurnSeconds / s.turnTimeSeconds
          : null,
      secondsLeft: s.remainingTurnSeconds,
      onRoll: canRoll ? ref.read(gameProvider.notifier).rollDice : null,
      onSwipe: canRoll && _rollStyle == RollStyle.swipe
          ? (speed) {
              _swipe = speed;
              ref.read(gameProvider.notifier).rollDice();
            }
          : null,
      dieKey: _dieKeys[p.index],
      dieAway: _flight?.player == p.index,
      homeClosed: GameEngine.homeClosed(p, s.customRules),
    );
  }

  RollStyle get _rollStyle => ref.watch(settingsProvider.select((v) => v.rollStyle));

  /// Sends the die across the board, the way it was swiped if it was.
  void _throwDie(GameState s) {
    final swipe = _swipe;
    _swipe = Offset.zero;
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    final table = _tableKey.currentContext?.findRenderObject() as RenderBox?;
    final board = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final die = _dieKeys[s.currentPlayerIndex].currentContext?.findRenderObject() as RenderBox?;
    if (table == null || board == null || die == null) return;
    setState(() => _flight = DieFlight(
          player: s.currentPlayerIndex,
          value: s.lastDiceValue,
          from: die.localToGlobal(die.size.center(Offset.zero), ancestor: table),
          board: board.localToGlobal(Offset.zero, ancestor: table) & board.size,
          swipe: swipe,
        ));
  }

  /// What can be changed in the middle of a game.
  Future<void> _changeSettings() async {
    if (_asking) return;
    final game = ref.read(gameProvider.notifier);
    _asking = true;
    game.pause();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cotton,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Consumer(builder: (_, ref, __) {
            final fast = ref.watch(settingsProvider.select((v) => v.fastBots));
            final bots = ref.watch(
                gameProvider.select((g) => g?.players.any((p) => p.isAI) ?? false));
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RollStyleChoice(),
                if (bots) ...[
                  const SectionTitle('Bot speed'),
                  ChoiceBar(
                    options: const [(false, 'Normal'), (true, 'Fast')],
                    value: fast,
                    onChanged: (v) {
                      ref.read(gameProvider.notifier).setFastBots(v);
                      ref.read(settingsProvider.notifier).setFastBots(v);
                    },
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    );
    _asking = false;
    if (mounted && !_navigated) game.resume();
  }

  /// Says what to do now, with the last thing that happened underneath.
  Widget _prompt(GameState s) {
    final p = s.shownPlayer;
    final people = s.players.where((p) => !p.isAI).length;
    final stuck = !p.isAI &&
        !_over(s) &&
        !s.isBusy &&
        !s.customRules.anyBringsCoinOut &&
        s.phase == GamePhase.rolling &&
        p.tokens.every((t) => t.isAtHome || t.isFinished);
    final String now;
    if (_over(s)) {
      final winner = s.rankedPlayers.first.name;
      now = winner == tr(ProfileNotifier.noName)
          ? tr('You win!')
          : tr('{name} wins!', {'name': winner});
    } else if (s.onlyBotsLeft && !s.isMoving) {
      now = people > 1
          ? tr('Only bots are left')
          : tr('You finished in place {n}',
              {'n': s.players.firstWhere((p) => !p.isAI).rank});
    } else if (s.isRolling) {
      now = p.isAI ? tr("{name}'s turn", {'name': p.name}) : tr('Rolling');
    } else if (p.isAI) {
      now = tr("{name}'s turn", {'name': p.name});
    } else if (s.isMoving) {
      now = tr('Moving');
    } else if (s.phase == GamePhase.moving) {
      now = people > 1
          ? tr('{name}, choose a pawn', {'name': p.name})
          : tr('Choose a pawn');
    } else {
      now = switch (_rollStyle) {
        RollStyle.auto => people > 1
            ? tr("{name}'s turn", {'name': p.name})
            : tr('Your turn'),
        RollStyle.swipe => people > 1
            ? tr('{name}, swipe the die', {'name': p.name})
            : tr('Swipe the die to throw it'),
        RollStyle.tap => people > 1
            ? tr('{name}, tap the die', {'name': p.name})
            : tr('Tap the die to roll'),
      };
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72, minWidth: double.infinity),
      child: Column(children: [
        Semantics(
          liveRegion: true,
          child: Text(now,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                  fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.cotton, height: 1.4)),
        ),
        Text(
            stuck
                ? tr(!s.customRules.oneBringsCoinOut
                    ? 'You need a 6 to bring a pawn out'
                    : s.customRules.sixBringsCoinOut
                        ? 'You need a 1 or a 6 to bring a pawn out'
                        : 'You need a 1 to bring a pawn out')
                : s.isMoving
                    ? tr('{name} rolled a {n}', {'name': p.name, 'n': s.lastDiceValue})
                    : s.isRolling || s.eventLog.isEmpty
                        ? ''
                        : s.eventLog.last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(fontSize: 15, color: const Color(0xFFB9D3D2), height: 1.4)),
      ]),
    );
  }

  Future<void> _confirmExit() async {
    if (_asking) return;
    final game = ref.read(gameProvider.notifier);
    final online = ref.read(gameProvider)?.isOnline ?? false;
    _asking = true;
    game.pause();
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Leave this game?')),
        content: Text(tr(online
            ? 'This game will not be saved.'
            : 'It stays saved. You can continue it from the home screen.')),
        actions: [
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, false)),
              child: Text(tr('Keep playing'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, true)),
              child: Text(tr('Leave'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.error))),
        ],
      ),
    );
    _asking = false;
    if (!mounted || _navigated) return;
    if (leave != true) {
      game.resume();
      return;
    }
    ref.read(statsProvider).log('game_left', {'mode': ref.read(gameProvider)?.gameMode ?? ''});
    _navigated = true;
    ref.read(gameProvider.notifier).resetGame();
    if (_isCup) ref.read(cupProvider.notifier).leave();
    if ((_isCup || _isChallenge) && context.canPop()) {
      context.pop(); // back to where it was started
    } else {
      context.go(_isTournament ? '/tournament/bracket' : '/home');
    }
  }
}
