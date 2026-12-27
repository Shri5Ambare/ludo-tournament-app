// lib/providers/profile_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/board_themes.dart';
import '../models/player_profile.dart';

final profileProvider = StateNotifierProvider<ProfileNotifier, PlayerProfile>(
    (ref) => ProfileNotifier());

/// The person who owns this phone: name, record and coins, kept on the device.
class ProfileNotifier extends StateNotifier<PlayerProfile> {
  static const String _key = 'me';
  static const int winCoins = 100;

  ProfileNotifier() : super(_load());

  static Box<PlayerProfile>? get _box =>
      Hive.isBoxOpen(AppConstants.profilesBox)
          ? Hive.box<PlayerProfile>(AppConstants.profilesBox)
          : null;

  static PlayerProfile _load() =>
      _box?.get(_key) ?? PlayerProfile(name: 'You', coins: 200);

  void _change(void Function(PlayerProfile p) edit) {
    final s = state;
    final next = PlayerProfile(
      id: s.id, name: s.name, avatarEmoji: s.avatarEmoji, wins: s.wins,
      losses: s.losses, coins: s.coins, xp: s.xp, level: s.level,
      winStreak: s.winStreak, bestRank: s.bestRank,
      gamesPlayed: s.gamesPlayed, tournamentsWon: s.tournamentsWon,
    );
    edit(next);
    state = next;
    _box?.put(_key, next);
  }

  void rename(String name) {
    if (name.trim().isNotEmpty) _change((p) => p.name = name.trim());
  }

  void addCoins(int amount) => _change((p) => p.coins += amount);

  void recordGame({required bool won}) => _change(
      (p) => won ? p.addWin(coinsEarned: winCoins) : p.addLoss());

  void recordTournamentWin() => _change((p) => p.tournamentsWon++);

  bool spend(int amount) {
    if (state.coins < amount) return false;
    _change((p) => p.coins -= amount);
    return true;
  }
}

final ownedBoardsProvider =
    StateNotifierProvider<OwnedBoardsNotifier, Set<String>>(
        (ref) => OwnedBoardsNotifier(ref));

class OwnedBoardsNotifier extends StateNotifier<Set<String>> {
  static const String _key = 'ownedBoards';
  final Ref _ref;

  OwnedBoardsNotifier(this._ref) : super(_load());

  static Set<String> _load() => {
        for (final t in BoardThemes.themes.values)
          if (t.price == 0) t.id,
        if (Hive.isBoxOpen(AppConstants.settingsBox))
          ...(Hive.box(AppConstants.settingsBox)
                  .get(_key, defaultValue: const []) as List)
              .cast<String>(),
      };

  bool buy(BoardThemeData board) {
    if (state.contains(board.id)) return true;
    if (!_ref.read(profileProvider.notifier).spend(board.price)) return false;
    state = {...state, board.id};
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      Hive.box(AppConstants.settingsBox).put(_key, state.toList());
    }
    return true;
  }
}
