// lib/providers/settings_provider.dart
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/l10n/words.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/board_themes.dart';
import '../core/theme/collection.dart';
import '../models/game_options.dart';
import '../services/reminder_service.dart';
import '../services/stats_service.dart';

// ─────────────────────────────────────────────
// Settings Model
// ─────────────────────────────────────────────

class AppSettings {
  final bool soundEnabled;
  final bool musicEnabled;
  final bool vibrationEnabled;
  final String boardTheme;
  final GameOptions options; // used for every new game
  final RollStyle rollStyle;
  final bool fastBots;
  final String pawnSet;
  final String dieStyle;
  final Map<CollectionKind, String> trials; // items borrowed for one game
  final String language; // empty until the player has chosen
  final bool shareStats;
  final int reminderMinutes; // after midnight; -1 when there is no reminder

  const AppSettings({
    this.soundEnabled = true,
    this.musicEnabled = true,
    this.vibrationEnabled = true,
    this.boardTheme = BoardThemes.classic,
    this.options = const GameOptions(),
    this.rollStyle = RollStyle.tap,
    this.fastBots = false,
    this.pawnSet = '',
    this.dieStyle = '',
    this.trials = const {},
    this.language = '',
    this.shareStats = true,
    this.reminderMinutes = -1,
  });

  bool get hasReminder => reminderMinutes >= 0;

  /// What is on the table: a borrowed item, or else the one in use.
  Collectible onTable(CollectionKind kind) => switch ((kind, trials[kind])) {
        (_, null) => inUse(kind),
        (CollectionKind.board, final id?) => BoardThemes.get(id),
        (CollectionKind.pawns, final id?) => PawnSet.get(id),
        (CollectionKind.die, final id?) => DieStyle.get(id),
      };

  /// The item of each kind now in use. Unknown ids fall back to the free one.
  Collectible inUse(CollectionKind kind) => switch (kind) {
        CollectionKind.board => BoardThemes.get(boardTheme),
        CollectionKind.pawns => PawnSet.get(pawnSet),
        CollectionKind.die => DieStyle.get(dieStyle),
      };

  AppSettings copyWith({
    bool? soundEnabled,
    bool? musicEnabled,
    bool? vibrationEnabled,
    String? boardTheme,
    GameOptions? options,
    RollStyle? rollStyle,
    bool? fastBots,
    String? pawnSet,
    String? dieStyle,
    Map<CollectionKind, String>? trials,
    String? language,
    bool? shareStats,
    int? reminderMinutes,
  }) {
    return AppSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      boardTheme: boardTheme ?? this.boardTheme,
      options: options ?? this.options,
      rollStyle: rollStyle ?? this.rollStyle,
      fastBots: fastBots ?? this.fastBots,
      pawnSet: pawnSet ?? this.pawnSet,
      dieStyle: dieStyle ?? this.dieStyle,
      trials: trials ?? this.trials,
      language: language ?? this.language,
      shareStats: shareStats ?? this.shareStats,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    );
  }
}

// ─────────────────────────────────────────────
// Provider
// ─────────────────────────────────────────────

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(ref);
});

class SettingsNotifier extends StateNotifier<AppSettings> {
  static const String languageKey = 'language';
  static const int defaultReminder = 19 * 60;
  final Ref _ref;

  SettingsNotifier(this._ref) : super(const AppSettings()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = AppSettings(
      soundEnabled:
          prefs.getBool(AppConstants.soundEnabledKey) ?? true,
      musicEnabled:
          prefs.getBool(AppConstants.musicEnabledKey) ?? true,
      vibrationEnabled:
          prefs.getBool(AppConstants.vibrationEnabledKey) ?? true,
      boardTheme:
          prefs.getString(AppConstants.boardThemeKey) ?? BoardThemes.classic,
      options: _readOptions(prefs),
      rollStyle: RollStyle.values.asNameMap()[prefs.getString('rollStyle')] ??
          RollStyle.tap,
      fastBots: prefs.getBool('fastBots') ?? false,
      pawnSet: prefs.getString('pawnSet') ?? '',
      dieStyle: prefs.getString('dieStyle') ?? '',
      trials: {
        for (final t in prefs.getStringList('trials') ?? const <String>[])
          CollectionKind.values.byName(t.split(':')[0]): t.split(':')[1]
      },
      language: prefs.getString(languageKey) ?? '',
      shareStats: prefs.getBool('shareStats') ?? true,
      reminderMinutes: prefs.getInt('reminderMinutes') ?? -1,
    );
    _ref.read(statsProvider).setWanted(state.shareStats);
    // Keeps the reminder at the same clock time after a move of time zone
    if (state.hasReminder) {
      _ref.read(reminderServiceProvider).schedule(state.reminderMinutes);
    }
  }

  static GameOptions _readOptions(SharedPreferences prefs) {
    final seconds =
        prefs.getInt('turnTimerSeconds') ?? AppConstants.defaultTurnSeconds;
    try {
      final saved = prefs.getString('gameOptions');
      if (saved != null) {
        return GameOptions.fromJson(jsonDecode(saved) as Map<String, dynamic>,
            turnSeconds: seconds);
      }
    } catch (_) {
      // Unreadable: start again from the standard game
    }
    return GameOptions(turnSeconds: seconds);
  }

  /// Keeps the player's way of playing for every game they start from now on.
  Future<void> setOptions(GameOptions options) async {
    state = state.copyWith(options: options);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('turnTimerSeconds', options.turnSeconds);
    await prefs.setString('gameOptions', jsonEncode(options.toJson()));
  }

  Future<void> setRollStyle(RollStyle style) async {
    state = state.copyWith(rollStyle: style);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rollStyle', style.name);
  }

  Future<void> _setTrials(Map<CollectionKind, String> trials) async {
    state = state.copyWith(trials: trials);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'trials', [for (final t in trials.entries) '${t.key.name}:${t.value}']);
  }

  /// Lends the player an item they don't own, for their next game.
  Future<void> tryOut(Collectible item) =>
      _setTrials({...state.trials, item.kind: item.id});

  /// Takes borrowed items back after a game. A cup has its own board, so a
  /// borrowed board waits for a game where it can be seen.
  Future<void> endTrials({required bool boardWasShown}) async {
    if (state.trials.isEmpty) return;
    await _setTrials({
      if (!boardWasShown && state.trials.containsKey(CollectionKind.board))
        CollectionKind.board: state.trials[CollectionKind.board]!,
    });
  }

  /// Puts something from the collection on the table.
  Future<void> use(Collectible item) async {
    if (state.trials.containsKey(item.kind)) {
      await _setTrials({...state.trials}..remove(item.kind));
    }
    if (item.kind == CollectionKind.board) return setBoardTheme(item.id);
    final pawns = item.kind == CollectionKind.pawns;
    state = pawns
        ? state.copyWith(pawnSet: item.id)
        : state.copyWith(dieStyle: item.id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(pawns ? 'pawnSet' : 'dieStyle', item.id);
  }

  /// Turns the daily reminder on at [minutes] after midnight, or off with -1.
  /// False if the player doesn't let the app show notifications.
  Future<bool> setReminder(int minutes) async {
    final reminders = _ref.read(reminderServiceProvider);
    if (minutes >= 0 && !await reminders.requestPermission()) return false;
    await reminders.schedule(minutes < 0 ? null : minutes);
    state = state.copyWith(reminderMinutes: minutes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('reminderMinutes', minutes);
    _ref.read(statsProvider).log('reminder_set', {'on': minutes < 0 ? 'no' : 'yes'});
    return true;
  }

  Future<void> setLanguage(String language) async {
    Words.use(language);
    state = state.copyWith(language: language);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(languageKey, language);
    if (state.hasReminder) {
      await _ref.read(reminderServiceProvider).schedule(state.reminderMinutes);
    }
  }

  Future<void> toggleShareStats() async {
    state = state.copyWith(shareStats: !state.shareStats);
    await _ref.read(statsProvider).setWanted(state.shareStats);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('shareStats', state.shareStats);
  }

  Future<void> setFastBots(bool fast) async {
    state = state.copyWith(fastBots: fast);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fastBots', fast);
  }

  Future<void> toggleSound() async {
    state = state.copyWith(soundEnabled: !state.soundEnabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.soundEnabledKey, state.soundEnabled);
  }

  Future<void> toggleMusic() async {
    state = state.copyWith(musicEnabled: !state.musicEnabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.musicEnabledKey, state.musicEnabled);
  }

  Future<void> toggleVibration() async {
    state = state.copyWith(vibrationEnabled: !state.vibrationEnabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.vibrationEnabledKey, state.vibrationEnabled);
  }

  Future<void> setBoardTheme(String theme) async {
    state = state.copyWith(boardTheme: theme);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.boardThemeKey, theme);
  }
}
