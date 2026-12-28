import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/constants/app_constants.dart';
import '../game_engine/game_storage.dart';
import '../game_engine/match_tally.dart';
import '../models/game_models.dart';

/// The one unfinished game, saved after every turn.
class SavedGame {
  final Map<String, dynamic> config; // what the game screen was opened with
  final GameState game;
  final MatchTally tally;
  final List<int> rolls; // rolls so far of each player, for challenge dice
  const SavedGame(
      {required this.config, required this.game, required this.tally, required this.rolls});

  /// Names a cup, tournament or challenge match, so it can be found again.
  String? get key => config['matchKey'] as String?;

  Map<String, dynamic> get resumeConfig => {...config, 'resume': true};
}

final savedGameProvider = StateNotifierProvider<SavedGameNotifier, SavedGame?>(
    (ref) => SavedGameNotifier());

class SavedGameNotifier extends StateNotifier<SavedGame?> {
  static const String _key = 'savedGame';

  SavedGameNotifier() : super(_load());

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  static SavedGame? _load() {
    final m = _box?.get(_key) as Map?;
    if (m == null) return null;
    try {
      final t = m['tally'] as List;
      return SavedGame(
        config: GameStorage.decodeConfig(m['config'] as Map),
        game: GameStorage.decode(m['game'] as Map),
        tally: MatchTally(
            cuts: t[0] as int, home: t[1] as int, out: t[2] as int, sixes: t[3] as int),
        rolls: List<int>.from(m['rolls'] as List),
      );
    } catch (e) {
      debugPrint('Saved game could not be read: $e'); // From another version
      return null;
    }
  }

  void save(SavedGame g) {
    state = g;
    _box?.put(_key, {
      'config': GameStorage.encodeConfig(g.config),
      'game': GameStorage.encode(g.game),
      'tally': [g.tally.cuts, g.tally.home, g.tally.out, g.tally.sixes],
      'rolls': g.rolls,
    });
  }

  void clear() {
    if (state == null) return;
    state = null;
    _box?.delete(_key);
  }
}
