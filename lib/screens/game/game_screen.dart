// lib/screens/game/game_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shake/shake.dart';
import '../../core/constants/app_constants.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_models.dart';
import '../../providers/chat_provider.dart';
import '../../providers/cup_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/missions_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tournament_provider.dart';
import '../../services/stats_service.dart';
import '../../widgets/board/ludo_board_widget.dart';
import '../../widgets/common/game_chat_widget.dart';
import '../../widgets/game/player_plate.dart';
import '../../widgets/ui/controls.dart';

class GameScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> config;
  const GameScreen({super.key, required this.config});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _started = false; // false while the provider still holds the last game
  bool _navigated = false;
  ShakeDetector? _shakeDetector;

  int get _localIndex => widget.config['localPlayerIndex'] as int? ?? 0;
  int? get _groupIndex => widget.config['tournamentGroupIndex'] as int?;
  bool get _isFinals => widget.config['isFinals'] as bool? ?? false;
  bool get _isTournament => _groupIndex != null || _isFinals;
  bool get _isCup => widget.config['isCup'] as bool? ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatProvider.notifier).clear();
      final configs =
          (widget.config['playerConfigs'] ?? widget.config['players']) as List?;
      _started = true;
      ref.read(gameProvider.notifier).initGame(
            playerConfigs: configs
                    ?.map((e) => Map<String, dynamic>.from(e as Map))
                    .toList() ??
                [
                  {'name': 'You', 'type': PlayerType.human},
                  {'name': 'Bot 1', 'type': PlayerType.ai},
                ],
            gameMode: widget.config['gameMode'] as String? ?? GameMode.classic,
            turnTimerSeconds: widget.config['turnTimerSeconds'] as int? ?? 30,
            customRules: widget.config['customRules'] as CustomRules? ??
                const CustomRules(),
            isOnline: widget.config['isOnline'] as bool? ?? false,
            fastBots: ref.read(settingsProvider).fastBots,
            roomId: widget.config['roomId'] as String?,
          );
      _shakeDetector = ShakeDetector.autoStart(
        onPhoneShake: (_) {
          if (mounted && !_navigated) ref.read(gameProvider.notifier).rollDice();
        },
      );
    });
  }

  @override
  void dispose() {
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

    final stats = ref.read(statsProvider);
    stats.log('game_finished', {
      'kind': _isCup
          ? 'cup'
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
      'gameConfig': widget.config,
      'missions': missions,
      'missionBonus': missions.any((m) => m.done) && ref.read(missionsProvider).allDone,
      'cup': cup,
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameProvider);
    if (s == null || !_started) {
      return const Scaffold(backgroundColor: AppColors.table);
    }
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
                !s.isFinished && inCorner(corner)?.index == s.currentPlayerIndex;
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
          child: Stack(children: [
            Column(children: [
              _topBar(s),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        plates(0, 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 14, 6, 18),
                          child: LudoBoardWidget(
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
                        if (s.onlyBotsLeft)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(48, 0, 48, 12),
                            child: BlockButton.text('See results',
                                onPressed:
                                    ref.read(gameProvider.notifier).skipToResult),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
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
    final title = _isCup
        ? widget.config['title'] as String
        : _isFinals
        ? 'Final'
        : _groupIndex != null
            ? 'Group ${String.fromCharCode(65 + _groupIndex!)}'
            : switch (s.gameMode) {
                GameMode.quick => 'Quick game',
                GameMode.master => 'Master game',
                _ => 'Classic game',
              };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(children: [
        IconButton(
          tooltip: 'Leave game',
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.cotton,
          onPressed: _confirmExit,
        ),
        Expanded(
          child: Text(title,
              textAlign: TextAlign.center,
              style: AppType.display(fontSize: 22, color: AppColors.cotton)),
        ),
        if (s.isOnline) const ChatFab(),
        if (!s.isOnline && s.players.any((p) => p.isAI))
          IconButton(
            tooltip: s.fastBots ? 'Bots: fast. Slow them down' : 'Bots: normal. Speed them up',
            isSelected: s.fastBots,
            icon: const Icon(Icons.fast_forward_rounded),
            color: s.fastBots ? AppColors.marigold : AppColors.cotton,
            onPressed: () {
              ref.read(gameProvider.notifier).setFastBots(!s.fastBots);
              ref.read(settingsProvider.notifier).setFastBots(!s.fastBots);
            },
          ),
        IconButton(
          tooltip: soundOn ? 'Turn sound off' : 'Turn sound on',
          icon: Icon(soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          color: AppColors.cotton,
          onPressed: ref.read(settingsProvider.notifier).toggleSound,
        ),
      ]),
    );
  }

  Widget _plate(GameState s, Player? p, {required bool mirrored}) {
    if (p == null) return const SizedBox(height: PlayerPlate.height);
    final active = p.index == s.currentPlayerIndex && !s.isFinished;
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
    );
  }

  /// Says what to do now, with the last thing that happened underneath.
  Widget _prompt(GameState s) {
    final p = s.currentPlayer;
    final people = s.players.where((p) => !p.isAI).length;
    final String now;
    if (s.isFinished) {
      final winner = s.rankedPlayers.first.name;
      now = winner == 'You' ? 'You win!' : '$winner wins!';
    } else if (s.onlyBotsLeft) {
      now = people > 1 ? 'Only bots are left' : 'You finished in place ${s.players.firstWhere((p) => !p.isAI).rank}';
    } else if (s.isRolling) {
      now = p.isAI ? "${p.name}'s turn" : 'Rolling';
    } else if (p.isAI) {
      now = "${p.name}'s turn";
    } else if (s.phase == GamePhase.moving) {
      now = people > 1 ? '${p.name}, choose a pawn' : 'Choose a pawn';
    } else {
      now = people > 1 ? '${p.name}, tap the die' : 'Tap the die to roll';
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
        Text(s.isRolling || s.eventLog.isEmpty ? '' : s.eventLog.last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(fontSize: 15, color: const Color(0xFFB9D3D2), height: 1.4)),
      ]),
    );
  }

  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave this game?'),
        content: Text(_isCup
            ? "This counts as a loss and uses up one of today's chances."
            : _isTournament
                ? "The match won't count. You can start it again from the bracket."
                : 'This game will not be saved.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Keep playing',
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Leave',
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.error))),
        ],
      ),
    );
    if (leave != true || !mounted || _navigated) return;
    ref.read(statsProvider).log('game_left', {'mode': ref.read(gameProvider)?.gameMode ?? ''});
    _navigated = true;
    ref.read(gameProvider.notifier).resetGame();
    if (_isCup) {
      ref.read(cupProvider.notifier).abandon();
      context.pop(); // back to the cup
    } else {
      context.go(_isTournament ? '/tournament/bracket' : '/home');
    }
  }
}
