import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/l10n/words.dart';
import '../core/constants/app_constants.dart';
import '../core/game_calendar.dart';
import '../core/theme/board_themes.dart';
import '../models/game_models.dart';
import 'profile_provider.dart';
import 'settings_provider.dart';

/// A trophy to win. Each week has one, played on its own board.
class Cup {
  final String id;
  final String place;
  final String boardId;
  final Color metal;
  const Cup(this.id, this.place, this.boardId, this.metal);

  String get name => tr('{place} Cup', {'place': tr(place)});
  BoardThemeData get board => BoardThemes.get(boardId);

  static const _gold = Color(0xFFF2B632), _silver = Color(0xFFC3CED6), _copper = Color(0xFFD9804A);

  static const List<Cup> all = [
    Cup('kathmandu', 'Kathmandu', BoardThemes.classic, _gold),
    Cup('chitwan', 'Chitwan', BoardThemes.playful, _copper),
    Cup('patan', 'Patan', BoardThemes.royal, _silver),
    Cup('gorkha', 'Gorkha', BoardThemes.dashain, _gold),
    Cup('lumbini', 'Lumbini', BoardThemes.forest, _silver),
    Cup('bhaktapur', 'Bhaktapur', BoardThemes.diwali, _copper),
    Cup('mustang', 'Mustang', BoardThemes.losar, _gold),
    Cup('thamel', 'Thamel', BoardThemes.neon, _silver),
    Cup('janakpur', 'Janakpur', BoardThemes.chhath, _copper),
    Cup('pokhara', 'Pokhara', BoardThemes.holi, _gold),
  ];

  static Cup ofWeek(int week) => all[week % all.length];
}

class CupRound {
  final String name;
  final int bots;
  final String gameMode;
  final String difficulty;
  final int places; // finishing this high or better goes through
  const CupRound(this.name,
      {required this.bots, required this.gameMode, required this.difficulty, this.places = 1});

  /// For example "Classic game against one hard bot. Finish first."
  String get detail => tr('${gameMode == GameMode.quick ? 'Quick' : 'Classic'} game against '
      '${bots > 1 ? '$bots bots' : difficulty == AIDifficulty.hard ? 'one hard bot' : 'one bot'}. '
      '${places == 1 ? 'Finish first' : 'Finish first or second'}.');

  String get missed => tr(places == 1
      ? 'Finish first to go through.'
      : 'Finish first or second to go through.');

  /// The name inside a sentence.
  String get inText => tr(name).toLowerCase();

  static const List<CupRound> all = [
    CupRound('First round', bots: 1, gameMode: GameMode.quick, difficulty: AIDifficulty.easy),
    CupRound('Quarter-final',
        bots: 3, gameMode: GameMode.quick, difficulty: AIDifficulty.medium, places: 2),
    CupRound('Semi-final', bots: 1, gameMode: GameMode.classic, difficulty: AIDifficulty.medium),
    CupRound('Final', bots: 1, gameMode: GameMode.classic, difficulty: AIDifficulty.hard),
  ];
}

class CupState {
  final String week; // its Monday
  final int weekNumber;
  final int round; // the next one to play; CupRound.all.length once the cup is won
  final String day;
  final int lost; // chances used today
  final int extra; // chances earned with ads today
  final Map<String, int> trophies; // cup id -> times won
  const CupState({
    this.week = '',
    this.weekNumber = 0,
    this.round = 0,
    this.day = '',
    this.lost = 0,
    this.extra = 0,
    this.trophies = const {},
  });

  Cup get cup => Cup.ofWeek(weekNumber);
  bool get won => round >= CupRound.all.length;
  int get chances => max(0, CupNotifier.chancesPerDay + extra - lost);
  bool get canEarnChance => !won && chances == 0 && extra < CupNotifier.extraPerDay;

  CupState copyWith({int? round, int? lost, int? extra, Map<String, int>? trophies}) => CupState(
        week: week,
        weekNumber: weekNumber,
        day: day,
        round: round ?? this.round,
        lost: lost ?? this.lost,
        extra: extra ?? this.extra,
        trophies: trophies ?? this.trophies,
      );
}

/// How a cup match ended.
class CupResult {
  final Cup cup;
  final CupRound round;
  final bool through;
  final bool wonCup;
  final int chances;
  const CupResult(
      {required this.cup,
      required this.round,
      required this.through,
      required this.wonCup,
      required this.chances});
}

final cupProvider =
    StateNotifierProvider<CupNotifier, CupState>((ref) => CupNotifier(ref));

/// Four matches against bots, to be won before the week ends.
class CupNotifier extends StateNotifier<CupState> {
  static const int chancesPerDay = 3;
  static const int extraPerDay = 3;
  static const int prize = 500;
  static const String _key = 'weeklyCup';
  final Ref _ref;
  final DateTime Function() _now;
  bool _playing = false;

  CupNotifier(this._ref, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const CupState()) {
    final saved = _box?.get(_key) as Map?;
    if (saved != null) {
      state = CupState(
        week: saved['week'] as String,
        weekNumber: saved['weekNumber'] as int,
        round: saved['round'] as int,
        day: saved['day'] as String,
        lost: saved['lost'] as int,
        extra: saved['extra'] as int,
        trophies: Map<String, int>.from(saved['trophies'] as Map),
      );
    }
    refresh();
  }

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  void _save(CupState s) {
    state = s;
    _box?.put(_key, {
      'week': s.week,
      'weekNumber': s.weekNumber,
      'round': s.round,
      'day': s.day,
      'lost': s.lost,
      'extra': s.extra,
      'trophies': s.trophies,
    });
  }

  int get daysLeft => GameCalendar.daysLeft(_now());

  /// Starts the new day's chances or the new week's cup. Waits for a match in
  /// progress, so one that runs past midnight still counts.
  void refresh() {
    if (_playing) return;
    final now = _now();
    final week = GameCalendar.week(now), day = GameCalendar.day(now);
    if (state.week == week && state.day == day) return;
    _save(CupState(
      week: week,
      weekNumber: GameCalendar.weekNumber(now),
      round: state.week == week ? state.round : 0,
      day: day,
      trophies: state.trophies,
    ));
  }

  /// Names the next match, so an unfinished one can be continued.
  String get matchKey => 'cup:${state.week}:${state.round}';

  /// Uses a chance and returns the set-up for the next match, or null if there
  /// is nothing to play. Winning gives the chance back.
  Map<String, dynamic>? start({required String name}) {
    refresh();
    if (state.won || state.chances == 0) return null;
    final round = CupRound.all[state.round];
    final options = _ref.read(settingsProvider).options;
    _save(state.copyWith(lost: state.lost + 1));
    _playing = true;
    final rivals = [for (final r in _rivals) tr(r)]
      ..remove(name)
      ..shuffle(Random(state.weekNumber * 10 + state.round));
    return {
      'matchKey': matchKey,
      'isCup': true,
      'title': round.name,
      'boardId': state.cup.boardId,
      'gameMode': round.gameMode,
      'turnTimerSeconds': options.turnSeconds,
      'customRules': options.rules,
      'playerConfigs': [
        {'name': name, 'type': PlayerType.human},
        for (final rival in rivals.take(round.bots))
          {'name': rival, 'type': PlayerType.ai, 'difficulty': round.difficulty},
      ],
    };
  }

  static const _rivals = [
    'Asmita', 'Bikram', 'Chandra', 'Dawa', 'Gita', 'Hari',
    'Kamala', 'Mingma', 'Nabin', 'Pema', 'Sabina', 'Suraj',
  ];

  CupResult? finish(int place) {
    if (!_playing) return null;
    final played = state;
    final round = CupRound.all[played.round];
    final through = place > 0 && place <= round.places;
    final wonCup = through && played.round == CupRound.all.length - 1;
    if (through) {
      _save(played.copyWith(
        round: played.round + 1,
        lost: max(0, played.lost - 1),
        trophies: wonCup
            ? {...played.trophies, played.cup.id: (played.trophies[played.cup.id] ?? 0) + 1}
            : null,
      ));
      if (wonCup) _ref.read(profileProvider.notifier).addCoins(prize);
    }
    final chances = state.chances;
    _playing = false;
    refresh();
    return CupResult(
        cup: played.cup, round: round, through: through, wonCup: wonCup, chances: chances);
  }

  /// Picks an unfinished match up again. False if its week or round is over,
  /// in which case it's just a game.
  bool carryOn(String? key) {
    refresh();
    return _playing = key == matchKey;
  }

  /// The player left the match for now. It stays saved.
  void leave() {
    _playing = false;
    refresh();
  }

  /// One more chance today, for watching an ad.
  void earnChance() {
    refresh();
    if (state.canEarnChance) _save(state.copyWith(extra: state.extra + 1));
  }
}
