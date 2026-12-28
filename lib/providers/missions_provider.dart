import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../core/constants/app_constants.dart';
import '../core/game_calendar.dart';
import '../game_engine/match_tally.dart';
import 'profile_provider.dart';

/// A finished game against bots.
class MatchReport {
  final MatchTally tally;
  final int place;
  final int players;
  final String gameMode;
  const MatchReport(
      {required this.tally, required this.place, required this.players, required this.gameMode});
}

enum MissionKind { play, win, cut, home, out, six, quick, master, topTwo }

class Mission {
  final MissionKind kind;
  final String text;
  final int goal;
  final int coins;
  const Mission(this.kind, this.goal, this.coins, this.text);

  String get id => '${kind.name}$goal';

  int gainFrom(MatchReport r) => switch (kind) {
        MissionKind.play => 1,
        MissionKind.win => r.place == 1 ? 1 : 0,
        MissionKind.cut => r.tally.cuts,
        MissionKind.home => r.tally.home,
        MissionKind.out => r.tally.out,
        MissionKind.six => r.tally.sixes,
        MissionKind.quick => r.gameMode == GameMode.quick ? 1 : 0,
        MissionKind.master => r.gameMode == GameMode.master ? 1 : 0,
        MissionKind.topTwo => r.players == 4 && r.place <= 2 ? 1 : 0,
      };

  /// Two or three games usually finish a day's missions.
  static const List<Mission> all = [
    Mission(MissionKind.play, 2, 60, 'Finish 2 games'),
    Mission(MissionKind.play, 3, 80, 'Finish 3 games'),
    Mission(MissionKind.win, 1, 80, 'Win a game'),
    Mission(MissionKind.win, 2, 120, 'Win 2 games'),
    Mission(MissionKind.cut, 2, 70, 'Cut 2 pawns'),
    Mission(MissionKind.cut, 4, 110, 'Cut 4 pawns'),
    Mission(MissionKind.home, 4, 60, 'Bring 4 pawns home'),
    Mission(MissionKind.home, 7, 90, 'Bring 7 pawns home'),
    Mission(MissionKind.out, 8, 60, 'Bring 8 pawns out of the yard'),
    Mission(MissionKind.six, 15, 60, 'Roll 15 sixes'),
    Mission(MissionKind.quick, 2, 70, 'Finish 2 quick games'),
    Mission(MissionKind.master, 1, 80, 'Finish a master game'),
    Mission(MissionKind.topTwo, 1, 90, 'Come first or second against 3 bots'),
  ];

  static Mission? byId(Object? id) {
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }
}

class MissionProgress {
  final Mission mission;
  final int count;
  const MissionProgress(this.mission, [this.count = 0]);
  bool get done => count >= mission.goal;
}

/// One ad a day buys a swap; the player then picks which mission to change.
enum SwapState { offered, choosing, used }

class MissionDay {
  final String day;
  final List<MissionProgress> missions;
  final SwapState swap;
  const MissionDay(this.day, this.missions, [this.swap = SwapState.offered]);
  bool get allDone => missions.every((m) => m.done);
  int get left => missions.where((m) => !m.done).length;
}

final missionsProvider = StateNotifierProvider<MissionsNotifier, MissionDay>(
    (ref) => MissionsNotifier(ref));

/// Three missions a day, the same all day, paid as soon as each is done.
class MissionsNotifier extends StateNotifier<MissionDay> {
  static const int perDay = 3;
  static const int bonus = 100; // for finishing all three
  static const String _key = 'missions';
  final Ref _ref;
  final DateTime Function() _now;

  MissionsNotifier(this._ref, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const MissionDay('', [])) {
    state = _load() ?? state;
    refresh();
  }

  static Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  static MissionDay? _load() {
    final saved = _box?.get(_key) as Map?;
    if (saved == null) return null;
    final missions = [
      for (final m in saved['missions'] as List)
        if (Mission.byId(m['id']) case final mission?)
          MissionProgress(mission, m['count'] as int)
    ];
    // A mission dropped in an update leaves a gap: deal the day again
    if (missions.length != perDay) return null;
    return MissionDay(saved['day'] as String, missions,
        SwapState.values.byName(saved['swap'] as String));
  }

  void _save(MissionDay day) {
    state = day;
    _box?.put(_key, {
      'day': day.day,
      'swap': day.swap.name,
      'missions': [
        for (final m in day.missions) {'id': m.mission.id, 'count': m.count}
      ],
    });
  }

  /// Deals new missions if the date has changed.
  void refresh() {
    final today = GameCalendar.day(_now());
    if (state.day == today) return;
    _save(MissionDay(today, [
      for (final m in _deal(Random(), perDay, const {})) MissionProgress(m)
    ]));
  }

  /// Picks missions of different kinds, none of them in [without].
  static List<Mission> _deal(Random random, int count, Set<MissionKind> without) {
    final kinds = [
      for (final k in MissionKind.values)
        if (!without.contains(k)) k
    ]..shuffle(random);
    return [
      for (final kind in kinds.take(count))
        ([for (final m in Mission.all) if (m.kind == kind) m]..shuffle(random)).first
    ];
  }

  /// Counts a finished game. Returns the missions it moved forward, and pays
  /// for any it completed. [MissionDay.allDone] turns true with the last one.
  List<MissionProgress> record(MatchReport report) {
    refresh();
    final moved = <MissionProgress>[];
    var coins = 0;
    final wasAllDone = state.allDone;
    final next = [
      for (final m in state.missions)
        () {
          final gain = m.done ? 0 : m.mission.gainFrom(report);
          if (gain == 0) return m;
          final after = MissionProgress(m.mission, min(m.count + gain, m.mission.goal));
          if (after.done) coins += m.mission.coins;
          moved.add(after);
          return after;
        }()
    ];
    _save(MissionDay(state.day, next, state.swap));
    if (state.allDone && !wasAllDone) coins += bonus;
    if (coins > 0) _ref.read(profileProvider.notifier).addCoins(coins);
    return moved;
  }

  /// The player watched the ad and may now pick a mission to change.
  void earnSwap() {
    if (state.swap == SwapState.offered) {
      _save(MissionDay(state.day, state.missions, SwapState.choosing));
    }
  }

  void swap(int index) {
    if (state.swap != SwapState.choosing || state.missions[index].done) return;
    final kinds = {for (final m in state.missions) m.mission.kind};
    final next = [...state.missions];
    next[index] = MissionProgress(_deal(Random(), 1, kinds).single);
    _save(MissionDay(state.day, next, SwapState.used));
  }
}
