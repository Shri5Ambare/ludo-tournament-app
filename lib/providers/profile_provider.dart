// lib/providers/profile_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/l10n/words.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/collection.dart';
import '../models/player_profile.dart';

final profileProvider = StateNotifierProvider<ProfileNotifier, PlayerProfile>(
    (ref) => ProfileNotifier());

/// The name to show, which is "You" until the player picks one.
extension ShownName on PlayerProfile {
  String get shownName => name == ProfileNotifier.noName ? tr(name) : name;
}

/// The person who owns this phone: name, record and coins, kept on the device.
class ProfileNotifier extends StateNotifier<PlayerProfile> {
  static const String _key = 'me';
  static const int winCoins = 100;
  static const int lossAdCoins = 100;
  static const String noName = 'You'; // until the player picks one

  ProfileNotifier() : super(_load());

  static Box<PlayerProfile>? get _box =>
      Hive.isBoxOpen(AppConstants.profilesBox)
          ? Hive.box<PlayerProfile>(AppConstants.profilesBox)
          : null;

  static PlayerProfile _load() =>
      _box?.get(_key) ?? PlayerProfile(name: noName, coins: 200);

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

final ownedProvider = StateNotifierProvider<OwnedNotifier, Set<String>>(
    (ref) => OwnedNotifier(ref));

/// Keys of everything the player owns, free items included.
class OwnedNotifier extends StateNotifier<Set<String>> {
  static const String _key = 'ownedBoards'; // from when boards were all there was
  final Ref _ref;

  OwnedNotifier(this._ref) : super(_load());

  static Set<String> _load() => {
        for (final item in Collection.all)
          if (item.price == 0) item.key,
        if (Hive.isBoxOpen(AppConstants.settingsBox))
          ...(Hive.box(AppConstants.settingsBox)
                  .get(_key, defaultValue: const []) as List)
              .cast<String>(),
      };

  bool buy(Collectible item) {
    if (state.contains(item.key)) return true;
    if (!_ref.read(profileProvider.notifier).spend(item.price)) return false;
    state = {...state, item.key};
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      Hive.box(AppConstants.settingsBox).put(_key, state.toList());
    }
    return true;
  }
}

/// Coins for watching an ad on the Collection page, a few times a day.
final freeCoinsProvider =
    StateNotifierProvider<FreeCoinsNotifier, int>((ref) => FreeCoinsNotifier(ref));

/// Holds how many free-coin ads are left today.
class FreeCoinsNotifier extends StateNotifier<int> {
  static const int perDay = 3;
  static const int coins = 100;
  static const String _key = 'freeCoins';
  final Ref _ref;
  final DateTime Function() _now;
  String _day = '';
  int _used = 0;

  FreeCoinsNotifier(this._ref, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(perDay) {
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      final saved = Hive.box(AppConstants.settingsBox).get(_key) as Map?;
      _day = saved?['day'] as String? ?? '';
      _used = saved?['used'] as int? ?? 0;
    }
    refresh();
  }

  /// Starts a new day's allowance if the date has changed.
  void refresh() {
    final today = _now().toIso8601String().substring(0, 10);
    if (_day != today) {
      _day = today;
      _used = 0;
    }
    state = perDay - _used;
  }

  void claim() {
    refresh();
    if (state == 0) return;
    _used++;
    state = perDay - _used;
    _ref.read(profileProvider.notifier).addCoins(coins);
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      Hive.box(AppConstants.settingsBox).put(_key, {'day': _day, 'used': _used});
    }
  }
}
