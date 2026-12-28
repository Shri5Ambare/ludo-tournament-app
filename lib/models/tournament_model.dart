// lib/models/tournament_model.dart
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import '../core/l10n/words.dart';
import '../core/constants/app_constants.dart';
import 'game_models.dart';

part 'tournament_model.g.dart';

enum TournamentStatus { setup, inProgress, completed }
enum TournamentType { offline, hotspot, online }

@HiveType(typeId: 1)
class TournamentModel extends HiveObject {
  @HiveField(0)
  late String id;

  @HiveField(1)
  late String name;

  @HiveField(2)
  late List<String> playerNames;

  @HiveField(3)
  late List<String> groupAssignments; // JSON encoded groups

  @HiveField(4)
  late String status; // TournamentStatus name

  @HiveField(5)
  late String type; // TournamentType name

  @HiveField(6)
  late String? championName;

  @HiveField(7)
  late DateTime createdAt;

  @HiveField(8)
  late String gameMode;

  @HiveField(9)
  late int turnTimerSeconds;
  
  @HiveField(10)
  late CustomRules customRules;

  TournamentModel({
    String? id,
    required this.name,
    required this.playerNames,
    this.groupAssignments = const [],
    this.status = 'setup',
    this.type = 'offline',
    this.championName,
    DateTime? createdAt,
    this.gameMode = GameMode.classic,
    this.turnTimerSeconds = AppConstants.defaultTurnSeconds,
    this.customRules = const CustomRules(),
  }) {
    this.id = id ?? const Uuid().v4();
    this.createdAt = createdAt ?? DateTime.now();
  }
}

/// Represents one tournament group (up to 4 players)
class TournamentGroup {
  final int groupIndex;
  final List<TournamentPlayer> players;
  String? winnerName;
  bool isComplete;

  TournamentGroup({
    required this.groupIndex,
    required this.players,
    this.winnerName,
    this.isComplete = false,
  });

  String get groupLabel => 'Group ${String.fromCharCode(65 + groupIndex)}'; // A, B, C, D
}

/// A player within a tournament
class TournamentPlayer {
  final String name;
  final bool isBot;
  final String avatarEmoji;

  const TournamentPlayer({
    required this.name,
    this.isBot = false,
    this.avatarEmoji = '🎮',
  });
}

/// Full tournament state (in-memory, not persisted to Hive directly)
class TournamentState {
  final String id;
  final String name;
  final List<TournamentGroup> groups;
  final TournamentType type;
  final String gameMode;
  final int turnTimerSeconds;
  final String botDifficulty;
  int currentRound; // 1 = group stage, 2 = finals
  List<TournamentPlayer> roundWinners;
  final CustomRules customRules;
  TournamentPlayer? champion;
  TournamentStatus status;

  TournamentState({
    required this.id,
    required this.name,
    required this.groups,
    required this.type,
    this.gameMode = GameMode.classic,
    this.turnTimerSeconds = AppConstants.defaultTurnSeconds,
    this.botDifficulty = AIDifficulty.medium,
    this.currentRound = 1,
    this.roundWinners = const [],
    this.customRules = const CustomRules(),
    this.champion,
    this.status = TournamentStatus.setup,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'groups': [
          for (final g in groups)
            {
              'players': [for (final p in g.players) [p.name, p.isBot]],
              'winner': g.winnerName,
              'complete': g.isComplete,
            }
        ],
        'gameMode': gameMode,
        'turnTimerSeconds': turnTimerSeconds,
        'botDifficulty': botDifficulty,
        'round': currentRound,
        'finalists': [for (final p in roundWinners) [p.name, p.isBot]],
        'rules': customRules.toJson(),
      };

  factory TournamentState.fromMap(Map m) {
    List<TournamentPlayer> players(Object? list) => [
          for (final p in list as List)
            TournamentPlayer(name: p[0] as String, isBot: p[1] as bool)
        ];
    return TournamentState(
      id: m['id'] as String,
      name: m['name'] as String,
      groups: [
        for (final (i, g) in (m['groups'] as List).indexed)
          TournamentGroup(
            groupIndex: i,
            players: players(g['players']),
            winnerName: g['winner'] as String?,
            isComplete: g['complete'] as bool,
          )
      ],
      type: TournamentType.offline,
      gameMode: m['gameMode'] as String,
      turnTimerSeconds: m['turnTimerSeconds'] as int,
      botDifficulty: m['botDifficulty'] as String,
      currentRound: m['round'] as int,
      roundWinners: players(m['finalists']),
      customRules: CustomRules.fromJson(Map<String, dynamic>.from(m['rules'] as Map)),
      status: TournamentStatus.inProgress,
    );
  }

  bool get isGroupStageComplete =>
      groups.every((g) => g.isComplete);

  bool get isComplete => status == TournamentStatus.completed;

  int get totalPlayers =>
      groups.fold(0, (sum, g) => sum + g.players.length);

  /// Deals players evenly into groups, then fills empty seats with bots.
  static List<TournamentGroup> buildGroups(List<String> playerNames,
      [Set<int> botIndexes = const {}]) {
    const size = AppConstants.playersPerGroup;
    final groupCount = (playerNames.length / size).ceil();
    final groups = List.generate(groupCount, (_) => <TournamentPlayer>[]);
    final used = <String>{};
    String unique(String name) {
      var candidate = name;
      for (var n = 2; !used.add(candidate); n++) {
        candidate = '$name $n';
      }
      return candidate;
    }

    for (var i = 0; i < playerNames.length; i++) {
      groups[i % groupCount].add(TournamentPlayer(
          name: unique(playerNames[i]), isBot: botIndexes.contains(i)));
    }
    var extra = 1;
    for (final g in groups) {
      while (g.length < size) {
        g.add(TournamentPlayer(name: unique(tr('Extra bot {n}', {'n': extra++})), isBot: true));
      }
    }
    return [
      for (var i = 0; i < groupCount; i++)
        TournamentGroup(groupIndex: i, players: groups[i]),
    ];
  }
}
