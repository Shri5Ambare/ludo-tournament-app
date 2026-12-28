import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';
import 'package:ludo_tournament_app/core/game_calendar.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/core/theme/board_themes.dart';
import 'package:ludo_tournament_app/game_engine/game_engine.dart';
import 'package:ludo_tournament_app/game_engine/match_tally.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/providers/cup_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/missions_provider.dart';
import 'package:ludo_tournament_app/providers/profile_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/cup_screen.dart';
import 'package:ludo_tournament_app/screens/home/missions_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/services/reminder_service.dart';
import 'package:ludo_tournament_app/widgets/board/ludo_board_widget.dart';
import 'package:ludo_tournament_app/widgets/ui/mission_row.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds, FakeAudio;

/// A game good enough to finish any one mission.
const greatGame = MatchReport(
    tally: MatchTally(cuts: 9, home: 9, out: 9, sixes: 20),
    place: 1,
    players: 4,
    gameMode: GameMode.quick);
const poorGame = MatchReport(
    tally: MatchTally(), place: 4, players: 4, gameMode: GameMode.classic);

class FakeReminders implements ReminderService {
  bool allowed = true;
  final scheduled = <int?>[];
  @override
  bool get isSupported => true;
  @override
  Future<bool> requestPermission() async => allowed;
  @override
  Future<void> schedule(int? minutes) async => scheduled.add(minutes);
}

void main() {
  late DateTime now;
  late ProviderContainer container;
  int coins() => container.read(profileProvider).coins;

  ProviderContainer open() => container = ProviderContainer(overrides: [
        missionsProvider.overrideWith((ref) => MissionsNotifier(ref, now: () => now)),
        cupProvider.overrideWith((ref) => CupNotifier(ref, now: () => now)),
        audioServiceProvider.overrideWithValue(FakeAudio()),
        adServiceProvider.overrideWithValue(FakeAds()),
      ]);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 30, 18); // a Wednesday
    open();
  });
  tearDown(() => container.dispose());

  test('weeks start on Monday and carry on over New Year', () {
    expect(GameCalendar.week(DateTime(2026, 12, 28)), '2026-12-28');
    expect(GameCalendar.week(DateTime(2027, 1, 3, 23, 59)), '2026-12-28');
    expect(GameCalendar.week(DateTime(2027, 1, 4)), '2027-01-04');
    expect(GameCalendar.weekNumber(DateTime(2027, 1, 4)),
        GameCalendar.weekNumber(DateTime(2027, 1, 3)) + 1);
    expect(GameCalendar.daysLeft(DateTime(2026, 12, 28)), 7);
    expect(GameCalendar.daysLeft(DateTime(2027, 1, 3)), 1);
  });

  test('the tally matches what happened, and leaves bots out', () {
    for (var game = 0; game < 40; game++) {
      var s = GameEngine.createInitialState(playerConfigs: [
        {'name': 'Me', 'type': PlayerType.human},
        for (var i = 1; i < 4; i++) {'name': 'Bot $i', 'type': PlayerType.ai},
      ]);
      var tally = const MatchTally();
      var cuts = 0;
      while (!s.isFinished) {
        final before = s;
        s = s.hasRolled
            ? GameEngine.moveToken(s, s.movableTokenIds.last)
            : GameEngine.applyDiceRoll(s, GameEngine.rollDice());
        tally += MatchTally.ofMove(before, s);
        // One move adds at most 6 lines, so only look at the new ones
        final fresh = s.eventLog.length < 30
            ? s.eventLog.skip(before.eventLog.length)
            : s.eventLog.skip(s.eventLog.lastIndexWhere((l) => l.contains('rolled a')).clamp(0, 29));
        if (before.currentPlayerIndex == 0 && !identical(before.eventLog, s.eventLog)) {
          cuts += fresh.where((l) => l.startsWith('Me cut ')).length;
        }
      }
      expect(tally.home, s.players[0].finishedTokenCount);
      expect(tally.out, greaterThanOrEqualTo(tally.home));
      expect(tally.cuts, cuts);
    }
  });

  group('missions', () {
    MissionsNotifier missions() => container.read(missionsProvider.notifier);
    MissionDay today() => container.read(missionsProvider);

    test('every mission has its own id and can be finished', () {
      expect(Mission.all.map((m) => m.id).toSet(), hasLength(Mission.all.length));
      const master = MatchReport(tally: MatchTally(), place: 4, players: 2, gameMode: GameMode.master);
      for (final m in Mission.all) {
        expect(m.gainFrom(m.kind == MissionKind.master ? master : greatGame), greaterThan(0));
      }
    });

    test('three of different kinds a day, dealt again tomorrow', () {
      final first = today();
      expect(first.missions.map((m) => m.mission.kind).toSet(), hasLength(3));
      missions().refresh();
      expect(identical(today(), first), isTrue);
      now = DateTime(2026, 12, 31, 0, 1);
      missions().refresh();
      expect(today().day, '2026-12-31');
      expect(today().missions.every((m) => m.count == 0), isTrue);
    });

    test('each pays once, with a bonus for all three', () {
      final prizes = today().missions.fold(0, (sum, m) => sum + m.mission.coins);
      var games = 0;
      while (!today().allDone && games++ < 5) {
        missions().record(greatGame);
        missions().record(const MatchReport(
            tally: MatchTally(), place: 4, players: 2, gameMode: GameMode.master));
      }
      expect(today().allDone, isTrue);
      expect(coins(), 200 + prizes + MissionsNotifier.bonus);
      expect(missions().record(greatGame), isEmpty);
      expect(coins(), 200 + prizes + MissionsNotifier.bonus);
    });

    test('one can be changed, only after the ad and only once', () {
      final before = [for (final m in today().missions) m.mission.id];
      missions().swap(1);
      expect([for (final m in today().missions) m.mission.id], before);
      missions().earnSwap();
      missions().swap(1);
      final after = [for (final m in today().missions) m.mission.id];
      expect(after[0], before[0]);
      expect(after[1], isNot(before[1]));
      expect(today().missions.map((m) => m.mission.kind).toSet(), hasLength(3));
      missions().earnSwap();
      missions().swap(0);
      expect([for (final m in today().missions) m.mission.id], after);
    });

    testWidgets('watching the ad lets the player tap a mission to change it', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.theme, home: const MissionsScreen())));
      final before = today().missions.first.mission.text;
      await tester.tap(find.text('Watch an ad to change a mission'));
      await tester.pumpAndSettle();
      expect(find.text('Tap the mission you want to change.'), findsOneWidget);
      await tester.tap(find.byType(MissionRow).first);
      await tester.pumpAndSettle();
      expect(find.text(before), findsNothing);
      expect(find.text('Watch an ad to change a mission'), findsNothing);
    });
  });

  group('weekly cup', () {
    CupNotifier cup() => container.read(cupProvider.notifier);
    CupState state() => container.read(cupProvider);

    test('ten different trophies on ten different boards', () {
      expect(Cup.all.map((c) => c.id).toSet(), hasLength(10));
      expect(Cup.all.map((c) => c.boardId).toSet(), BoardThemes.all.toSet());
    });

    test('four wins take the trophy and use no chances', () {
      for (var i = 0; i < 4; i++) {
        final match = cup().start(name: 'You')!;
        expect((match['playerConfigs'] as List), hasLength(CupRound.all[i].bots + 1));
        final result = cup().finish(CupRound.all[i].places)!;
        expect(result.through, isTrue);
        expect(result.wonCup, i == 3);
      }
      expect(state().won, isTrue);
      expect(state().chances, 3);
      expect(state().trophies, {state().cup.id: 1});
      expect(coins(), 200 + CupNotifier.prize);
      expect(cup().start(name: 'You'), isNull);
    });

    test('losing or leaving costs a chance, and ads add three at most', () {
      cup().start(name: 'You');
      expect(cup().finish(2)!.through, isFalse);
      cup().start(name: 'You');
      cup().abandon();
      cup().earnChance();
      expect(state().chances, 1, reason: 'no ad is offered while chances are left');
      cup().start(name: 'You');
      cup().finish(2);
      for (var i = 0; i < 3; i++) {
        expect(cup().start(name: 'You'), isNull);
        cup().earnChance();
        expect(state().chances, 1);
        cup().start(name: 'You');
        cup().finish(2);
      }
      cup().earnChance();
      expect(state().chances, 0);

      now = DateTime(2026, 12, 31, 8);
      cup().refresh();
      expect(state().chances, 3);
    });

    test('progress lasts the week; trophies stay', () {
      cup().start(name: 'You');
      cup().finish(1);
      now = DateTime(2027, 1, 3, 9);
      cup().refresh();
      expect(state().round, 1);
      final last = state().cup.id;
      now = DateTime(2027, 1, 4, 9);
      cup().refresh();
      expect(state().round, 0);
      expect(state().cup.id, isNot(last));
    });

    test('a final that runs past Sunday midnight still counts', () {
      for (var i = 0; i < 3; i++) {
        cup().start(name: 'You');
        cup().finish(1);
      }
      final cupId = state().cup.id;
      now = DateTime(2027, 1, 3, 23, 55);
      cup().start(name: 'You');
      now = DateTime(2027, 1, 4, 0, 4);
      cup().refresh(); // as when the app is reopened
      expect(cup().finish(1)!.wonCup, isTrue);
      expect(state().trophies, {cupId: 1});
      expect(state().round, 0, reason: 'the new cup has started');
    });

    test('a rival never has the same name as the player', () {
      for (var i = 0; i < 2; i++) {
        final match = cup().start(name: 'Pema')!;
        final names = [for (final p in match['playerConfigs'] as List) (p as Map)['name']];
        expect(names.toSet(), hasLength(names.length));
        cup().finish(1);
      }
    });

    testWidgets('a match runs on the cup board and leads back to the cup', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: '/home', routes: [
        GoRoute(path: '/home', builder: (_, __) => const Text('HOME')),
        GoRoute(path: '/cup', builder: (_, __) => const CupScreen()),
        GoRoute(path: '/game', builder: (_, s) => GameScreen(config: s.extra! as Map<String, dynamic>)),
        GoRoute(path: '/result', builder: (_, s) => ResultScreen(results: s.extra! as Map<String, dynamic>)),
      ]);
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }

      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router)));
      router.push('/cup');
      await settle();

      // Leaving is a loss
      await tester.tap(find.text('Play the first round'));
      await settle();
      expect(find.text('First round'), findsOneWidget);
      expect(tester.widget<LudoBoardWidget>(find.byType(LudoBoardWidget)).boardId,
          state().cup.boardId);
      await tester.tap(find.byTooltip('Leave game'));
      await settle();
      await tester.tap(find.text('Leave'));
      await settle();
      expect(find.textContaining('You have 2 chances left today'), findsOneWidget);

      // Winning goes through
      await tester.tap(find.text('Play the first round'));
      await settle();
      final game = container.read(gameProvider.notifier);
      final s = game.state!;
      game.state = s.copyWith(phase: GamePhase.finished, players: [
        s.players[0].copyWith(rank: 1),
        s.players[1].copyWith(rank: 2),
      ]);
      await settle();
      expect(find.text("You're through to the quarter-final"), findsOneWidget);
      await tester.tap(find.text('Back to the cup'));
      await settle();
      expect(find.text('Play the quarter-final'), findsOneWidget);
      expect(find.textContaining('You have 2 chances left today'), findsOneWidget);
      expect(tester.takeException(), isNull);
      game.resetGame();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  test('missions and the cup survive closing the app', () async {
    final folder = Directory.systemTemp.createTempSync('ludo');
    Hive.init(folder.path);
    await Hive.openBox(AppConstants.settingsBox);
    addTearDown(() async {
      await Hive.close();
      folder.deleteSync(recursive: true);
    });
    container.dispose();
    open();
    container.read(missionsProvider.notifier)
      ..record(greatGame)
      ..earnSwap();
    container.read(cupProvider.notifier)
      ..start(name: 'You')
      ..finish(1)
      ..start(name: 'You')
      ..finish(4);
    final missions = container.read(missionsProvider), cup = container.read(cupProvider);
    container.dispose();
    await Hive.close();

    Hive.init(folder.path);
    await Hive.openBox(AppConstants.settingsBox);
    open();
    final again = container.read(missionsProvider), cupAgain = container.read(cupProvider);
    expect([for (final m in again.missions) (m.mission.id, m.count)],
        [for (final m in missions.missions) (m.mission.id, m.count)]);
    expect(again.swap, missions.swap);
    expect((cupAgain.round, cupAgain.chances, cupAgain.cup.id), (1, 2, cup.cup.id));
  });

  test('a poor game still counts as finished, and nothing else', () {
    for (final m in Mission.all) {
      expect(m.gainFrom(poorGame), m.kind == MissionKind.play ? 1 : 0);
    }
  });

  group('daily reminder', () {
    late FakeReminders reminders;
    late ProviderContainer c;
    setUp(() {
      reminders = FakeReminders();
      c = ProviderContainer(
          overrides: [reminderServiceProvider.overrideWithValue(reminders)]);
    });
    tearDown(() => c.dispose());

    test('is off until turned on, and needs permission', () async {
      final settings = c.read(settingsProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(settingsProvider).hasReminder, isFalse);
      expect(reminders.scheduled, isEmpty);

      reminders.allowed = false;
      expect(await settings.setReminder(19 * 60), isFalse);
      expect(c.read(settingsProvider).hasReminder, isFalse);
      expect(reminders.scheduled, isEmpty);

      reminders.allowed = true;
      expect(await settings.setReminder(19 * 60), isTrue);
      expect(c.read(settingsProvider).reminderMinutes, 19 * 60);
      reminders.allowed = false;
      expect(await settings.setReminder(-1), isTrue, reason: 'off never needs permission');
      expect(reminders.scheduled, [19 * 60, null]);
    });

    test('comes today if the time is still ahead, otherwise tomorrow', () {
      final evening = DateTime(2026, 12, 31, 18);
      expect(ReminderService.nextAt(19 * 60 + 5, evening), DateTime(2026, 12, 31, 19, 5));
      expect(ReminderService.nextAt(18 * 60, evening), DateTime(2027, 1, 1, 18));
      expect(ReminderService.nextAt(0, evening), DateTime(2027, 1, 1));
    });
  });
}
