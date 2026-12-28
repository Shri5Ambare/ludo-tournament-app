// lib/providers/tournament_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import '../models/tournament_model.dart';
import '../models/game_models.dart';
import '../game_engine/game_engine.dart';
import 'tournament_history.dart';
import '../core/constants/app_constants.dart';

final tournamentProvider =
    StateNotifierProvider<TournamentNotifier, TournamentState?>((ref) {
  return TournamentNotifier();
});

class TournamentNotifier extends StateNotifier<TournamentState?> {
  static const String _key = 'tournamentInProgress';

  TournamentNotifier() : super(_load());

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  static TournamentState? _load() {
    final m = _box?.get(_key) as Map?;
    if (m == null) return null;
    try {
      return TournamentState.fromMap(m);
    } catch (_) {
      return null; // Saved by another version
    }
  }

  @override
  set state(TournamentState? value) {
    super.state = value;
    value == null || value.isComplete
        ? _box?.delete(_key)
        : _box?.put(_key, value.toMap());
  }

  /// Create and initialize a new tournament
  void createTournament({
    required String name,
    required List<String> playerNames,
    Set<int> botIndexes = const {},
    required TournamentType type,
    String gameMode = GameMode.classic,
    int turnTimerSeconds = AppConstants.defaultTurnSeconds,
    String botDifficulty = AIDifficulty.medium,
    CustomRules customRules = const CustomRules(),
  }) {
    final groups = TournamentState.buildGroups(playerNames, botIndexes);
    state = TournamentState(
      id: const Uuid().v4(),
      name: name,
      groups: groups,
      type: type,
      gameMode: gameMode,
      turnTimerSeconds: turnTimerSeconds,
      botDifficulty: botDifficulty,
      customRules: customRules,
      status: TournamentStatus.inProgress,
    );
  }

  /// Mark a group game as complete with a winner
  void completeGroupGame(int groupIndex, String winnerName) {
    final current = state;
    if (current == null) return;

    final updatedGroups = List<TournamentGroup>.from(current.groups);
    final group = updatedGroups[groupIndex];
    updatedGroups[groupIndex] = TournamentGroup(
      groupIndex: group.groupIndex,
      players: group.players,
      winnerName: winnerName,
      isComplete: true,
    );
    
    // Check if all groups are done
    if (updatedGroups.every((g) => g.isComplete)) {
      _startFinals(updatedGroups);
    } else {
      state = TournamentState(
        id: current.id,
        name: current.name,
        groups: updatedGroups,
        type: current.type,
        gameMode: current.gameMode,
        turnTimerSeconds: current.turnTimerSeconds,
        botDifficulty: current.botDifficulty,
        customRules: current.customRules,
        currentRound: current.currentRound,
        roundWinners: current.roundWinners,
        status: current.status,
      );
    }
  }

  void _startFinals(List<TournamentGroup> groups) {
    final current = state;
    if (current == null) return;

    // Reuse the group entry so a bot that qualifies stays a bot
    final winners = groups
        .where((g) => g.winnerName != null)
        .map((g) => g.players.firstWhere(
              (p) => p.name == g.winnerName,
              orElse: () => TournamentPlayer(name: g.winnerName!),
            ))
        .toList();

    state = TournamentState(
      id: current.id,
      name: current.name,
      groups: groups,
      type: current.type,
      gameMode: current.gameMode,
      turnTimerSeconds: current.turnTimerSeconds,
      botDifficulty: current.botDifficulty,
      customRules: current.customRules,
      currentRound: 2,
      roundWinners: winners,
      status: TournamentStatus.inProgress,
    );
  }

  /// Complete the finals round
  void completeFinals(String championName) {
    final current = state;
    if (current == null) return;

    state = TournamentState(
      id: current.id,
      name: current.name,
      groups: current.groups,
      type: current.type,
      gameMode: current.gameMode,
      turnTimerSeconds: current.turnTimerSeconds,
      botDifficulty: current.botDifficulty,
      customRules: current.customRules,
      currentRound: current.currentRound,
      roundWinners: current.roundWinners,
      champion: current.roundWinners.firstWhere(
        (p) => p.name == championName,
        orElse: () => TournamentPlayer(name: championName),
      ),
      status: TournamentStatus.completed,
    );
    TournamentHistory.add(TournamentRecord(
      name: current.name,
      champion: championName,
      playerCount: current.totalPlayers,
      finishedAt: DateTime.now(),
    ));
  }

  /// Plays a match with no people in it instantly, and records the winner.
  void playBotMatch({int? groupIndex}) {
    final current = state;
    if (current == null) return;
    final players = groupIndex == null
        ? current.roundWinners
        : current.groups[groupIndex].players;
    final end = GameEngine.playOut(GameEngine.createInitialState(
      playerConfigs: [
        for (final p in players) {'name': p.name, 'type': PlayerType.ai}
      ],
      gameMode: current.gameMode,
      customRules: current.customRules,
    ));
    final winner = end.players[end.winnerId!].name;
    groupIndex == null
        ? completeFinals(winner)
        : completeGroupGame(groupIndex, winner);
  }

  void reset() => state = null;
}
