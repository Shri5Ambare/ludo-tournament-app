import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/l10n/words.dart';
import '../core/constants/app_constants.dart';
import '../game_engine/challenge.dart';
import '../models/game_models.dart';

/// One set of dice, with everyone's score on it.
class Challenge {
  final int seed;
  final String gameMode;
  final bool started; // everyone gets one try
  final int? myScore;
  final Map<String, int> friends;
  const Challenge(
      {required this.seed,
      required this.gameMode,
      this.started = false,
      this.myScore,
      this.friends = const {}});

  String get matchKey => 'challenge:$seed:$gameMode';

  /// The best friend's name and score, if any have played.
  (String, int)? get rival {
    if (friends.isEmpty) return null;
    final best = friends.entries.reduce((a, b) => b.value > a.value ? b : a);
    return (best.key, best.value);
  }

  Challenge copyWith({bool? started, int? myScore, Map<String, int>? friends}) => Challenge(
        seed: seed,
        gameMode: gameMode,
        started: started ?? this.started,
        myScore: myScore ?? this.myScore,
        friends: friends ?? this.friends,
      );
}

/// What came of a message the player pasted.
enum JoinResult { notFound, own, added, updated }

final challengesProvider =
    StateNotifierProvider<ChallengesNotifier, List<Challenge>>((ref) => ChallengesNotifier());

/// Challenges sent and received, newest first. They live in the messages
/// friends send each other, so no server is needed.
class ChallengesNotifier extends StateNotifier<List<Challenge>> {
  static const int _limit = 30;
  static const String _key = 'challenges';

  ChallengesNotifier() : super(_load());

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  static List<Challenge> _load() => [
        for (final m in _box?.get(_key, defaultValue: const []) as List? ?? const [])
          Challenge(
            seed: m['seed'] as int,
            gameMode: m['mode'] as String,
            started: m['started'] as bool,
            myScore: m['mine'] as int?,
            friends: Map<String, int>.from(m['friends'] as Map),
          )
      ];

  void _put(Challenge c) {
    state = [
      c,
      for (final old in state)
        if (old.matchKey != c.matchKey) old
    ].take(_limit).toList();
    _box?.put(_key, [
      for (final c in state)
        {
          'seed': c.seed,
          'mode': c.gameMode,
          'started': c.started,
          'mine': c.myScore,
          'friends': c.friends,
        }
    ]);
  }

  Challenge? find(String? key) {
    for (final c in state) {
      if (c.matchKey == key) return c;
    }
    return null;
  }

  Challenge create(String gameMode) {
    final random = Random();
    int seed;
    do {
      seed = random.nextInt(ChallengeCode.seeds);
    } while (!ChallengeDice(seed).startsWell);
    final c = Challenge(seed: seed, gameMode: gameMode);
    _put(c);
    return c;
  }

  /// Reads a friend's message. [myName] tells the player's own code apart.
  JoinResult join(String message, {required String myName}) {
    final code = ChallengeCode.find(message);
    if (code == null) return JoinResult.notFound;
    final fresh = Challenge(seed: code.seed, gameMode: code.gameMode);
    final known = find(fresh.matchKey);
    final name = code.name ?? tr('A friend');
    if (known != null && known.myScore == code.score && name == myName) {
      return JoinResult.own;
    }
    _put((known ?? fresh)
        .copyWith(friends: {...?known?.friends, name: code.score}));
    return known == null ? JoinResult.added : JoinResult.updated;
  }

  /// Sets up the player's one try.
  Map<String, dynamic> start(Challenge c, {required String name}) {
    _put(c.copyWith(started: true));
    return {
      'matchKey': c.matchKey,
      'title': 'Challenge',
      'isChallenge': true,
      'challengeSeed': c.seed,
      'gameMode': c.gameMode,
      'playerConfigs': [
        {'name': name, 'type': PlayerType.human},
        {'name': tr('Bot'), 'type': PlayerType.ai, 'difficulty': AIDifficulty.medium},
      ],
    };
  }

  Challenge? finish(String? key, int score) {
    final c = find(key);
    if (c == null || c.myScore != null) return c;
    final done = c.copyWith(started: true, myScore: score);
    _put(done);
    return done;
  }
}
