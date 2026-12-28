import '../models/game_models.dart';

/// Turns a game in progress into plain values that can be saved, and back.
class GameStorage {
  static Map<String, dynamic> encode(GameState s) => {
        'players': [
          for (final p in s.players)
            {
              'index': p.index,
              'seat': p.seat,
              'name': p.name,
              'type': p.type.name,
              'difficulty': p.aiDifficulty,
              'rank': p.rank,
              'hasCut': p.hasCut,
              'tokensToWin': p.tokensToWin,
              'ones': p.consecutiveOnes,
              'tokens': [
                for (final t in p.tokens) [t.id, t.state.name, t.position]
              ],
            }
        ],
        'current': s.currentPlayerIndex,
        'dice': s.diceValue,
        'hasRolled': s.hasRolled,
        'phase': s.phase.name,
        'movable': s.movableTokenIds,
        'sixes': s.consecutiveSixes,
        'lastDice': s.lastDiceValue,
        'log': s.eventLog,
        'winner': s.winnerId,
        'mode': s.gameMode,
        'turnTime': s.turnTimeSeconds,
        'rules': s.customRules.toJson(),
      };

  static GameState decode(Map m) => GameState(
        players: [
          for (final p in m['players'] as List)
            Player(
              index: p['index'] as int,
              seat: p['seat'] as int,
              name: p['name'] as String,
              type: PlayerType.values.byName(p['type'] as String),
              aiDifficulty: p['difficulty'] as String,
              rank: p['rank'] as int,
              hasCut: p['hasCut'] as bool,
              tokensToWin: p['tokensToWin'] as int,
              consecutiveOnes: p['ones'] as int,
              tokens: [
                for (final t in p['tokens'] as List)
                  Token(
                    id: t[0] as int,
                    playerIndex: p['index'] as int,
                    seat: p['seat'] as int,
                    state: TokenState.values.byName(t[1] as String),
                    position: t[2] as int,
                  )
              ],
            )
        ],
        currentPlayerIndex: m['current'] as int,
        diceValue: m['dice'] as int,
        hasRolled: m['hasRolled'] as bool,
        phase: GamePhase.values.byName(m['phase'] as String),
        movableTokenIds: List<int>.from(m['movable'] as List),
        consecutiveSixes: m['sixes'] as int,
        lastDiceValue: m['lastDice'] as int,
        eventLog: List<String>.from(m['log'] as List),
        winnerId: m['winner'] as int?,
        gameMode: m['mode'] as String,
        turnTimeSeconds: m['turnTime'] as int,
        remainingTurnSeconds: m['turnTime'] as int,
        customRules: CustomRules.fromJson(Map<String, dynamic>.from(m['rules'] as Map)),
      );

  /// The set-up a game screen was opened with, which "Play again" needs too.
  static Map<String, dynamic> encodeConfig(Map<String, dynamic> config) => {
        for (final MapEntry(:key, :value) in config.entries)
          if (key == 'playerConfigs')
            key: [
              for (final p in value as List)
                {...p as Map, 'type': (p['type'] as PlayerType? ?? PlayerType.human).name}
            ]
          else if (value is CustomRules)
            key: value.toJson()
          else
            key: value
      };

  static Map<String, dynamic> decodeConfig(Map config) => {
        for (final MapEntry(:key, :value) in config.entries)
          key as String: switch (key) {
            'playerConfigs' => [
                for (final p in value as List)
                  {
                    ...Map<String, dynamic>.from(p as Map),
                    'type': PlayerType.values.byName(p['type'] as String),
                  }
              ],
            'customRules' => CustomRules.fromJson(Map<String, dynamic>.from(value as Map)),
            _ => value,
          }
      };
}
