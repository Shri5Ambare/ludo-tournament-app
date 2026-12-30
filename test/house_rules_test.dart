import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ludo_tournament_app/ai/ai_engine.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';
import 'package:ludo_tournament_app/core/constants/board_paths.dart';
import 'package:ludo_tournament_app/core/motion.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/game_engine/game_engine.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/game_options.dart';
import 'package:ludo_tournament_app/providers/challenge_provider.dart';
import 'package:ludo_tournament_app/providers/cup_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/settings/rules_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/widgets/board/road_signs.dart';
import 'package:ludo_tournament_app/widgets/game/player_plate.dart';
import 'package:ludo_tournament_app/widgets/game/thrown_die.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAudio;

GameState game(CustomRules rules, {int players = 2, String mode = GameMode.classic}) =>
    GameEngine.createInitialState(
      playerConfigs: [
        for (var i = 0; i < players; i++) {'name': 'P$i', 'type': PlayerType.human}
      ],
      gameMode: mode,
      customRules: rules,
    );

/// Puts pawns on steps of their own path; -1 is the yard, 58 is home.
GameState place(GameState s, List<List<int>> steps, {int turn = 0}) => s.copyWith(
      currentPlayerIndex: turn,
      players: [
        for (final p in s.players)
          p.copyWith(tokens: [
            for (final t in p.tokens)
              t.copyWith(
                position: steps[p.index][t.id],
                state: switch (steps[p.index][t.id]) {
                  -1 => TokenState.home,
                  58 => TokenState.finished,
                  >= 52 => TokenState.safe,
                  _ => TokenState.active,
                },
              )
          ])
      ],
    );

List<int> movable(GameState s, int die) =>
    GameEngine.getMovableTokens(s, s.currentPlayer, die);

void main() {
  group('rules', () {
    // With two players the second starts 26 squares after the first, so its
    // step 0 is the first player's step 26
    test('which numbers bring a pawn out', () {
      List<int> out(CustomRules r) =>
          [for (var d = 1; d <= 6; d++) if (movable(game(r), d).isNotEmpty) d];
      expect(out(const CustomRules()), [6], reason: 'classic Ludo');
      expect(out(const CustomRules(oneBringsCoinOut: true)), [1, 6]);
      expect(out(const CustomRules(oneBringsCoinOut: true, sixBringsCoinOut: false)), [1]);
      expect(out(const CustomRules(anyBringsCoinOut: true)), [1, 2, 3, 4, 5, 6]);
      expect(out(const CustomRules(oneBringsCoinOut: false, sixBringsCoinOut: false)), [6],
          reason: 'a game nobody can start would never end');
    });

    test('pawns can start on the board', () {
      final s = game(const CustomRules(startPawnsOut: 2));
      for (final p in s.players) {
        expect(p.tokens.map((t) => t.position), [0, 0, -1, -1]);
      }
      expect(movable(s, 3), [0, 1]);
    });

    test('a 1 can give another turn', () {
      for (final on in [false, true]) {
        final s = place(game(CustomRules(oneGivesExtraTurn: on)),
            [[5, -1, -1, -1], [-1, -1, -1, -1]]);
        final after = GameEngine.moveToken(
            s.copyWith(diceValue: 1, phase: GamePhase.moving, hasRolled: true), 0);
        expect(after.currentPlayerIndex, on ? 0 : 1);
      }
    });

    test('with cutting off, pawns share a square', () {
      final s = place(game(const CustomRules(cutsEnabled: false, mustCutToEnterHomeLane: true)),
          [[27, 49, -1, -1], [3, -1, -1, -1]]);
      final after = GameEngine.moveToken(s.copyWith(diceValue: 2), 0);
      expect(after.players[1].tokens[0].position, 3);
      // Nobody could ever get home if a cut were still needed first
      expect(GameEngine.destination(s.players, s.players[0], s.players[0].tokens[1], 3, s.customRules),
          greaterThanOrEqualTo(BoardPaths.homeLaneStart));
    });

    test('two pawns together are safe, but one alone is not', () {
      for (final (rules, together, cut) in [
        (const CustomRules(), true, true),
        (const CustomRules(pairsAreSafe: true), true, false),
        (const CustomRules(pairsAreSafe: true), false, true),
      ]) {
        final s = place(game(rules), [[27, -1, -1, -1], [3, together ? 3 : 9, -1, -1]]);
        final after = GameEngine.moveToken(s.copyWith(diceValue: 2), 0);
        expect(after.players[1].tokens[0].isAtHome, cut);
        expect(after.players[0].tokens[0].position, 29);
      }
    });

    test('two pawns together block the road for others only', () {
      final s = place(game(const CustomRules(pairsBlock: true)),
          [[27, 25, -1, -1], [3, 3, -1, -1]]);
      expect(movable(s, 1), contains(0));
      expect(movable(s, 2), isNot(contains(0)), reason: 'on the pair');
      expect(movable(s, 5), isNot(anyElement(isIn([0, 1]))), reason: 'past the pair');
      expect(movable(s.copyWith(currentPlayerIndex: 1), 4), containsAll([0, 1]));
    });

    test('home can take a higher number', () {
      final steps = [[55, -1, -1, -1], [-1, -1, -1, -1]];
      expect(movable(place(game(const CustomRules()), steps), 5), isEmpty);
      final s = place(game(const CustomRules(exactHome: false)), steps);
      expect(movable(s, 5), [0]);
      final after = GameEngine.moveToken(s.copyWith(diceValue: 5), 0);
      expect(after.players[0].tokens[0].isFinished, isTrue);
    });

    test('the first winner can end the game, the rest placed by progress', () {
      final s = place(game(const CustomRules(endAtFirstWin: true), players: 4), [
        [58, 58, 58, 56],
        [3, -1, -1, -1],
        [58, 40, -1, -1],
        [20, 9, -1, -1],
      ]);
      final after = GameEngine.moveToken(s.copyWith(diceValue: 1), 3);
      expect(after.isFinished, isTrue);
      expect(after.players.map((p) => p.rank), [1, 4, 2, 3]);
      final standard = GameEngine.moveToken(
          s.copyWith(diceValue: 1, customRules: const CustomRules()), 3);
      expect(standard.isFinished, isFalse);
    });

    test('the player is only asked when the choice matters', () {
      GameState roll(List<int> mine, int die) => GameEngine.applyDiceRoll(
          place(game(const CustomRules()), [mine, [-1, -1, -1, -1]]), die);
      expect(roll([-1, -1, -1, -1], 6).players[0].activeTokens, hasLength(1),
          reason: 'four pawns in the yard are the same choice');
      expect(roll([7, 7, -1, -1], 3).hasRolled, isFalse, reason: 'two on one square');
      expect(roll([7, 9, -1, -1], 3).movableTokenIds, [0, 1]);
      expect(roll([7, -1, -1, -1], 6).movableTokenIds, hasLength(4));
    });

    test('a third six in a row is not played', () {
      final s = place(game(const CustomRules()), [[5, 9, -1, -1], [-1, -1, -1, -1]]);
      var now = s;
      for (var i = 0; i < 2; i++) {
        now = GameEngine.applyDiceRoll(now, 6);
        now = GameEngine.moveToken(now, 0);
        expect(now.currentPlayerIndex, 0, reason: 'a six gives another turn');
      }
      expect(GameEngine.losesTurn(now, 6), isTrue);
      expect(GameEngine.losesTurn(now, 5), isFalse);
      final lost = GameEngine.applyDiceRoll(now, 6);
      expect(lost.currentPlayerIndex, 1);
      expect(lost.players[0].tokens, now.players[0].tokens);
      expect(lost.eventLog.last, 'P0 rolled 3 sixes and lost the turn.');
      // Three 1s mean nothing in classic Ludo
      now = s;
      for (var i = 0; i < 3; i++) {
        now = GameEngine.applyDiceRoll(now.copyWith(currentPlayerIndex: 0), 1);
        now = GameEngine.moveToken(now, 0);
      }
      expect(now.players[0].tokens[0].position, 8);
    });

    test('the way home stays shut until a pawn is cut', () {
      const rules = CustomRules(mustCutToEnterHomeLane: true);
      final s = place(game(rules), [[49, 24, -1, -1], [1, -1, -1, -1]]);
      expect(GameEngine.homeClosed(s.players[0], rules), isTrue);
      final past = GameEngine.moveToken(s.copyWith(diceValue: 3), 0);
      expect(past.players[0].tokens[0].position, 0, reason: 'round again');
      expect(past.eventLog.last, 'P0 must cut a pawn before going home.');
      expect(Motion.passesGate(Motion.between(s, past)), Motion.hop);
      expect(SignMove.between(s, past, Motion.between(s, past)).single.kind, SignKind.gateKnock);

      final cut = GameEngine.moveToken(s.copyWith(diceValue: 3), 1);
      expect(GameEngine.homeClosed(cut.players[0], rules), isFalse);
      expect(cut.eventLog.last, 'P0 cut a pawn. The way home is open!');
      final sign = SignMove.between(s, cut, Motion.between(s, cut)).single;
      expect(sign.kind, SignKind.gateOpens);
      expect(sign.start, Motion.total(Motion.between(s, cut)), reason: 'after the cut pawn is back');
      expect(GameEngine.moveToken(cut.copyWith(diceValue: 3, currentPlayerIndex: 0), 0)
          .players[0].tokens[0].position, 53);
      expect(GameEngine.homeClosed(s.players[0], const CustomRules()), isFalse);
      expect(
          GameEngine.homeClosed(s.players[0],
              const CustomRules(mustCutToEnterHomeLane: true, cutsEnabled: false)),
          isFalse);
    });

    test('a blocked pawn shows which pair stops it', () {
      const rules = CustomRules(pairsBlock: true);
      final s = place(game(rules), [[27, -1, -1, -1], [3, 3, -1, -1]])
          .copyWith(isRolling: true, lastDiceValue: 4);
      final after = GameEngine.applyDiceRoll(s.copyWith(isRolling: false), 4);
      expect(after.eventLog.last, "P0 can't get past the two pawns.");
      final sign = SignMove.between(s, after, const []).single;
      expect((sign.kind, sign.place), (SignKind.pairBump, 29));
    });

    test('any mix of rules plays to the end with every bot', () {
      final random = Random(5);
      for (var n = 0; n < 240; n++) {
        bool b() => random.nextBool();
        final rules = CustomRules(
          sixGivesExtraTurn: b(), sixBringsCoinOut: b(), safeZonesEnabled: b(),
          tripleOneKillsOwn: b(), tripleOneSkipsTurn: b(), tripleSixBringsCoinOut: b(),
          tripleSixForfeit: b(), cutGrantsExtraTurn: b(), homeGrantsExtraTurn: b(),
          mustCutToEnterHomeLane: b(), mustCutIfCuttable: b(), oneBringsCoinOut: b(),
          anyBringsCoinOut: b(), startPawnsOut: random.nextInt(5), oneGivesExtraTurn: b(),
          cutsEnabled: b(), pairsAreSafe: b(), pairsBlock: b(), exactHome: b(), endAtFirstWin: b(),
        );
        final level = [AIDifficulty.easy, AIDifficulty.medium, AIDifficulty.hard][n % 3];
        var s = game(rules,
            players: 2 + n % 3,
            mode: [GameMode.classic, GameMode.quick, GameMode.master][random.nextInt(3)]);
        var turns = 0;
        while (!s.isFinished) {
          expect(++turns, lessThan(60000), reason: 'never ends: ${rules.toJson()}');
          s = s.hasRolled
              ? GameEngine.moveToken(s, AIEngine.chooseToken(
                  player: s.currentPlayer,
                  movableTokenIds: s.movableTokenIds,
                  allPlayers: s.players,
                  diceValue: s.diceValue,
                  difficulty: level,
                  rules: s.customRules))
              : GameEngine.applyDiceRoll(s, random.nextInt(6) + 1);
        }
        expect(s.players.map((p) => p.rank).toSet(), {for (var i = 1; i <= s.players.length; i++) i});
      }
    });
  });

  group('one set of rules for every game', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    Future<ProviderContainer> open() async {
      final c = ProviderContainer(
          overrides: [audioServiceProvider.overrideWithValue(FakeAudio())]);
      addTearDown(c.dispose);
      c.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return c;
    }

    test('kept after the app is closed, and used by the cup but not by challenges', () async {
      const rules = CustomRules(pairsBlock: true, startPawnsOut: 1);
      final first = await open();
      await first.read(settingsProvider.notifier).setOptions(const GameOptions(
          mode: GameMode.quick, turnSeconds: 45, difficulty: AIDifficulty.hard, rules: rules));
      await first.read(settingsProvider.notifier).setRollStyle(RollStyle.auto);

      final later = await open();
      final s = later.read(settingsProvider);
      expect(s.options.rules, rules);
      expect(s.options.mode, GameMode.quick);
      expect(s.options.difficulty, AIDifficulty.hard);
      expect(s.options.turnSeconds, 45);
      expect(s.rollStyle, RollStyle.auto);

      final cup = later.read(cupProvider.notifier).start(name: 'Asha')!;
      expect(cup['customRules'], rules);
      expect(cup['turnTimerSeconds'], 45);
      final challenges = later.read(challengesProvider.notifier);
      expect(challenges.start(challenges.create(GameMode.quick), name: 'Asha'),
          isNot(contains('customRules')));
    });

    test('rules saved before the classic standard keep only what was changed', () async {
      SharedPreferences.setMockInitialValues({
        'gameOptions': '{"mode":"classic","difficulty":"hard","rules":{"oneBringsCoinOut":true,'
            '"tripleOneKillsOwn":true,"tripleOneSkipsTurn":false,"tripleSixBringsCoinOut":true,'
            '"tripleSixForfeit":false,"mustCutToEnterHomeLane":true}}',
      });
      final c = await open();
      final now = c.read(settingsProvider).options;
      expect(now.rules, const CustomRules(mustCutToEnterHomeLane: true));
      // Going back to the old way is a choice, and stays
      await c.read(settingsProvider.notifier).setOptions(
          now.copyWith(rules: now.rules.copyWith(oneBringsCoinOut: true)));
      expect((await open()).read(settingsProvider).options.rules,
          const CustomRules(mustCutToEnterHomeLane: true, oneBringsCoinOut: true));
    });

    test('unreadable rules fall back to the standard game', () async {
      SharedPreferences.setMockInitialValues({'gameOptions': '{oops', 'turnTimerSeconds': 60});
      final s = (await open()).read(settingsProvider);
      expect(s.options.rules, const CustomRules());
      expect(s.options.turnSeconds, 60);
    });

    testWidgets('a rule changed on the page is used by the next game', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = ProviderContainer(
          overrides: [audioServiceProvider.overrideWithValue(FakeAudio())]);
      addTearDown(c.dispose);
      Map<String, dynamic>? started;
      final router = GoRouter(initialLocation: '/lobby', routes: [
        GoRoute(path: '/lobby', builder: (_, __) => const GameLobbyScreen(config: {'mode': 'ai'})),
        GoRoute(path: '/rules', builder: (_, __) => const RulesScreen()),
        GoRoute(
            path: '/game',
            builder: (_, s) {
              started = s.extra as Map<String, dynamic>;
              return const SizedBox();
            }),
      ]);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('House rules'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Standard rules'), findsOneWidget);
      await tester.ensureVisible(find.text('House rules'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('House rules'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 or 6'));
      await tester.pumpAndSettle();
      final block = find.widgetWithText(SwitchListTile, 'Two pawns together block the road');
      await tester.scrollUntilVisible(block, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(block);
      await tester.pumpAndSettle();
      await tester.tap(block);
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('2 changed'), findsOneWidget);
      await tester.tap(find.text('Start game'));
      await tester.pumpAndSettle();
      expect(started!['customRules'],
          const CustomRules(oneBringsCoinOut: true, pairsBlock: true));
    });
  });

  test('a thrown die stays on the table and stops on the board', () {
    final random = Random(3);
    const board = Rect.fromLTWH(6, 160, 348, 348);
    for (var n = 0; n < 2000; n++) {
      final from = Offset(random.nextDouble() * 360, random.nextBool() ? 110 : 560);
      final flight = DieFlight(
          player: 0,
          value: 3,
          from: from,
          board: board,
          random: random,
          swipe: n % 5 == 0
              ? Offset.zero
              : Offset(random.nextDouble() - .5, random.nextDouble() - .5) * 16000);
      expect((flight.at(0) - from).distance, lessThan(.01));
      expect(board.deflate(30).contains(flight.at(1)), isTrue);
      for (var t = 0.0; t < 1; t += .05) {
        expect(const Rect.fromLTRB(-60, 50, 420, 620).contains(flight.at(t)), isTrue);
      }
    }
  });

  group('rolling', () {
    late ProviderContainer c;

    Future<void> openGame(WidgetTester tester, RollStyle style) async {
      SharedPreferences.setMockInitialValues({'rollStyle': style.name});
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      c = ProviderContainer(overrides: [audioServiceProvider.overrideWithValue(FakeAudio())]);
      addTearDown(c.dispose);
      c.read(settingsProvider);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const GameScreen(config: {
            'playerConfigs': [
              {'name': 'Asha', 'type': PlayerType.human},
              {'name': 'Bot', 'type': PlayerType.ai},
            ],
          }),
        ),
      ));
      await tester.pump();
      await tester.pump();
    }

    Future<void> close(WidgetTester tester) async {
      c.read(gameProvider.notifier).resetGame();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }

    testWidgets('automatic rolls without a touch', (tester) async {
      await openGame(tester, RollStyle.auto);
      expect(find.text('Your turn'), findsOneWidget);
      expect(c.read(gameProvider)!.isRolling, isFalse);
      await tester.pump(Motion.autoRollWaits);
      expect(c.read(gameProvider)!.isRolling, isTrue);
      expect(find.byType(ThrownDie), findsNothing);
      await close(tester);
    });

    testWidgets('tapping never rolls by itself', (tester) async {
      await openGame(tester, RollStyle.tap);
      await tester.pump(const Duration(seconds: 5));
      expect(c.read(gameProvider)!.isRolling, isFalse);
      await tester.drag(find.byType(PlayerPlate).last, const Offset(60, -120));
      await tester.pump();
      expect(c.read(gameProvider)!.isRolling, isFalse);
      await close(tester);
    });

    testWidgets('a swipe throws the die across the board', (tester) async {
      await openGame(tester, RollStyle.swipe);
      expect(find.text('Swipe the die to throw it'), findsOneWidget);
      final plate = find.byWidgetPredicate((w) => w is PlayerPlate && w.active);
      await tester.fling(plate, const Offset(40, -90), 1200);
      await tester.pump();
      expect(c.read(gameProvider)!.isRolling, isTrue);
      expect(find.byType(ThrownDie), findsOneWidget);
      expect(tester.widget<PlayerPlate>(plate).dieAway, isTrue);
      await tester.pump(Motion.throwDie - const Duration(milliseconds: 60));
      expect(c.read(gameProvider)!.isRolling, isTrue, reason: 'still rolling');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(ThrownDie), findsNothing);
      await close(tester);
    });

    testWidgets('the turn stays with a player until their pawn has landed', (tester) async {
      await openGame(tester, RollStyle.tap);
      final game = c.read(gameProvider.notifier);
      game.state = place(game.state!, [[4, 9, -1, -1], [5, -1, -1, -1]]).copyWith(
          diceValue: 5, lastDiceValue: 5, hasRolled: true, phase: GamePhase.moving, movableTokenIds: [0, 1]);
      await tester.pump();
      game.selectToken(1);
      await tester.pump(const Duration(milliseconds: 300));
      final s = game.state!;
      expect(s.isMoving, isTrue);
      expect(s.currentPlayerIndex, 1, reason: 'the rules have moved on');
      expect(s.shownPlayer.index, 0);
      expect(find.text('Moving'), findsOneWidget);
      expect(find.text("Bot's turn"), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text("Bot's turn"), findsOneWidget);
      await close(tester);
    });

    testWidgets('winning shows once the last pawn is home', (tester) async {
      await openGame(tester, RollStyle.tap);
      final game = c.read(gameProvider.notifier);
      game.state = place(game.state!, [[58, 58, 58, 54], [5, -1, -1, -1]]).copyWith(
          diceValue: 3, lastDiceValue: 3, hasRolled: true, phase: GamePhase.moving, movableTokenIds: [3]);
      await tester.pump();
      game.selectToken(3);
      await tester.pump(const Duration(milliseconds: 250));
      expect(game.state!.isFinished, isTrue);
      expect(find.textContaining('win'), findsNothing);
      expect(find.text('Place 1'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Place 1'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a cut is what the table talks about', (tester) async {
      await openGame(tester, RollStyle.tap);
      final game = c.read(gameProvider.notifier);
      game.state = place(game.state!, [[24, 2, -1, -1], [1, -1, -1, -1]]).copyWith(
          diceValue: 3, lastDiceValue: 3, hasRolled: true, phase: GamePhase.moving, movableTokenIds: [0, 1]);
      await tester.pump();
      game.selectToken(0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Asha cut Bot!'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.text('Asha cut Bot!'), findsOneWidget);
      expect(find.text('Tap the die to roll'), findsOneWidget, reason: 'cutting gives another turn');
      await close(tester);
    });

    testWidgets('the lock leaves the plate when the gate opens', (tester) async {
      await openGame(tester, RollStyle.tap);
      final game = c.read(gameProvider.notifier);
      game.state = place(game.state!, [[24, 2, -1, -1], [1, -1, -1, -1]]).copyWith(
          customRules: const CustomRules(mustCutToEnterHomeLane: true, pairsBlock: true),
          diceValue: 3, lastDiceValue: 3, hasRolled: true, phase: GamePhase.moving, movableTokenIds: [0, 1]);
      await tester.pump();
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
      game.selectToken(0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2), reason: 'not before the pawn lands');
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text('Asha cut a pawn. The way home is open!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400)); // while the gate swings
      await close(tester);
    });

    testWidgets('the way of rolling can be changed during a game', (tester) async {
      await openGame(tester, RollStyle.tap);
      await tester.tap(find.byTooltip('Die and bot speed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automatic'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(c.read(gameProvider)!.isRolling, isFalse, reason: 'waits while the sheet is open');
      await tester.tapAt(const Offset(180, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(Motion.autoRollWaits);
      expect(c.read(gameProvider)!.isRolling, isTrue);
      await close(tester);
    });
  });
}
