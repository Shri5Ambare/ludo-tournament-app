import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:ludo_tournament_app/ai/ai_engine.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/core/theme/board_themes.dart';
import 'package:ludo_tournament_app/core/theme/collection.dart';
import 'package:ludo_tournament_app/game_engine/challenge.dart';
import 'package:ludo_tournament_app/game_engine/game_engine.dart';
import 'package:ludo_tournament_app/game_engine/game_storage.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/challenge_provider.dart';
import 'package:ludo_tournament_app/providers/cup_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/profile_provider.dart';
import 'package:ludo_tournament_app/providers/saved_game_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/collection_screen.dart';
import 'package:ludo_tournament_app/screens/home/cup_screen.dart';
import 'package:ludo_tournament_app/screens/home/home_screen.dart';
import 'package:ludo_tournament_app/screens/social/challenge_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/services/share_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds, FakeAudio;

class FakeShare implements ShareService {
  final sent = <String>[];
  @override
  Future<void> shareText(String text) async => sent.add(text);
}

void main() {
  late ProviderContainer container;
  late FakeShare share;
  late GoRouter router;

  ProviderContainer phone() {
    share = FakeShare();
    return container = ProviderContainer(overrides: [
      audioServiceProvider.overrideWithValue(FakeAudio()),
      adServiceProvider.overrideWithValue(FakeAds()),
      shareServiceProvider.overrideWithValue(share),
    ]);
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> settle(WidgetTester tester, [int halfSeconds = 8]) async {
    for (var i = 0; i < halfSeconds; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> openApp(WidgetTester tester, {String at = '/home'}) async {
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    phone();
    addTearDown(container.dispose);
    router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
      GoRoute(path: '/lobby', builder: (_, s) => GameLobbyScreen(config: s.extra! as Map<String, dynamic>)),
      GoRoute(path: '/challenge', builder: (_, __) => const ChallengeScreen()),
      GoRoute(path: '/cup', builder: (_, __) => const CupScreen()),
      GoRoute(path: '/shop', builder: (_, __) => const CollectionScreen()),
      GoRoute(path: '/game', builder: (_, s) => GameScreen(config: s.extra! as Map<String, dynamic>)),
      GoRoute(path: '/result', builder: (_, s) => ResultScreen(results: s.extra! as Map<String, dynamic>)),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router)));
    if (at != '/home') router.push(at);
    await settle(tester, 2);
  }

  Future<void> closeApp(WidgetTester tester) async {
    container.read(gameProvider.notifier).resetGame();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<void> leaveGame(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Leave game'));
    await settle(tester, 2);
    await tester.tap(find.text('Leave'));
    await settle(tester, 3);
  }

  /// Ends the game with the player [ahead] squares in front of a bot that
  /// never left its yard.
  void finishWith({required bool win}) {
    final game = container.read(gameProvider.notifier);
    final s = game.state!;
    Player end(Player p, bool won) => p.copyWith(rank: won ? 1 : 2, tokens: [
          for (final t in p.tokens)
            won
                ? t.copyWith(state: TokenState.finished, position: 58)
                : t.copyWith(state: TokenState.home, position: -1)
        ]);
    game.state = s.copyWith(
        phase: GamePhase.finished,
        isMoving: false,
        isRolling: false,
        players: [end(s.players[0], win), end(s.players[1], !win)]);
  }

  group('challenge dice and codes', () {
    test('never change, or friends on different versions get different dice', () {
      const dice = ChallengeDice(123456);
      expect([for (var n = 0; n < 12; n++) dice.roll(0, n)], goldenYou);
      expect([for (var n = 0; n < 12; n++) dice.roll(1, n)], goldenBot);
      expect(
          const ChallengeCode(
                  seed: 123456, gameMode: GameMode.quick, score: 63, name: 'Asha')
              .encode(),
          goldenCode);
    });

    test('are fair', () {
      final count = List.filled(7, 0);
      for (var seed = 0; seed < 600; seed++) {
        for (var n = 0; n < 100; n++) {
          count[ChallengeDice(seed).roll(seed % 2, n)]++;
        }
      }
      for (var v = 1; v <= 6; v++) {
        expect(count[v], closeTo(10000, 400));
      }
    });

    test('codes survive a trip through a whole message', () {
      for (final (seed, mode, score, name) in [
        (0, GameMode.quick, -232, null),
        (ChallengeCode.seeds - 1, GameMode.classic, 232, 'Purushottam Kr'),
        (555, GameMode.quick, 0, 'आशा'),
        (777, GameMode.classic, -1, 'Ram-Hari'),
      ]) {
        final message = challengeMessage(
            Challenge(seed: seed, gameMode: mode, myScore: score), name);
        for (final text in [message, message.replaceAll('\n', ' '), message.toLowerCase()]) {
          final code = ChallengeCode.find(text)!;
          expect((code.seed, code.gameMode, code.score), (seed, mode, score));
        }
        expect(ChallengeCode.find(message)!.name, name?.replaceAll('-', ' '));
      }
    });

    test('mistyped codes and other text are refused', () {
      expect(ChallengeCode.find(''), isNull);
      expect(ChallengeCode.find('Hello, want to play Ludo Tournament tomorrow?'), isNull);
      final good = const ChallengeCode(seed: 4242, gameMode: GameMode.quick, score: 12)
          .encode()
          .substring(5);
      var accepted = 0;
      for (var i = 0; i < 8; i++) {
        for (final c in '0123456789ABCDEFGHJKMNPQRSTVWXYZ'.split('')) {
          final typo = good.replaceRange(i, i + 1, c);
          if (typo != good && ChallengeCode.find('LUDO-$typo') != null) accepted++;
        }
      }
      expect(accepted, lessThanOrEqualTo(2)); // of 248
    });

    test('the winner is always ahead, the loser always behind', () {
      for (var game = 0; game < 60; game++) {
        final end = GameEngine.playOut(GameEngine.createInitialState(
          gameMode: game.isEven ? GameMode.quick : GameMode.classic,
          playerConfigs: [
            {'name': 'You', 'type': PlayerType.human},
            {'name': 'Bot', 'type': PlayerType.ai},
          ],
        ));
        final score = squaresAhead(end, 0);
        expect(score, end.winnerId == 0 ? greaterThan(0) : lessThan(0));
        expect(score.abs(), lessThanOrEqualTo(232));
      }
    });

    test('the same moves give everyone the same game', () {
      GameState play() {
        const dice = ChallengeDice(98765);
        final rolls = [0, 0];
        var s = GameEngine.createInitialState(gameMode: GameMode.quick, playerConfigs: [
          {'name': 'You', 'type': PlayerType.human},
          {'name': 'Bot', 'type': PlayerType.ai},
        ]);
        while (!s.isFinished) {
          final p = s.currentPlayer;
          s = s.hasRolled
              ? GameEngine.moveToken(
                  s,
                  AIEngine.chooseToken(
                      player: p,
                      movableTokenIds: s.movableTokenIds,
                      allPlayers: s.players,
                      diceValue: s.diceValue,
                      difficulty: AIDifficulty.medium))
              : GameEngine.applyDiceRoll(s, dice.roll(p.index, rolls[p.index]++));
        }
        return s;
      }

      expect(play(), play());
    });
  });

  group('saved games', () {
    test('every position can be saved and read back unchanged', () {
      for (final mode in [GameMode.classic, GameMode.quick, GameMode.master]) {
        var s = GameEngine.createInitialState(
          gameMode: mode,
          customRules: const CustomRules(mustCutToEnterHomeLane: true),
          playerConfigs: [
            {'name': 'Asha', 'type': PlayerType.human},
            for (var i = 1; i < 4; i++) {'name': 'Bot $i', 'type': PlayerType.ai, 'difficulty': 'hard'},
          ],
        );
        while (!s.isFinished) {
          s = s.hasRolled
              ? GameEngine.moveToken(s, s.movableTokenIds.first)
              : GameEngine.applyDiceRoll(s, GameEngine.rollDice());
          final back = GameStorage.decode(jsonDecode(jsonEncode(GameStorage.encode(s))) as Map);
          expect(back, s);
          expect(back.eventLog, s.eventLog);
          expect(back.turnTimeSeconds, s.turnTimeSeconds);
          expect(back.players[1].aiDifficulty, 'hard');
          expect(back.gameMode, mode);
        }
      }
    });

    test('a game, tournament and challenge survive closing the app', () async {
      final folder = Directory.systemTemp.createTempSync('ludo');
      Hive.init(folder.path);
      await Hive.openBox(AppConstants.settingsBox);
      addTearDown(() async {
        await Hive.close();
        folder.deleteSync(recursive: true);
      });
      phone();
      container.read(tournamentProvider.notifier)
        ..createTournament(
            name: 'Friday cup',
            playerNames: List.generate(8, (i) => 'P$i'),
            botIndexes: {4, 5, 6, 7},
            type: TournamentType.offline)
        ..completeGroupGame(0, 'P0');
      final challenges = container.read(challengesProvider.notifier);
      final config = challenges.start(challenges.create(GameMode.quick), name: 'Asha');
      final game = container.read(gameProvider.notifier)
        ..initGame(
            playerConfigs: List<Map<String, dynamic>>.from(config['playerConfigs'] as List),
            gameMode: GameMode.quick,
            challengeSeed: config['challengeSeed'] as int,
            config: config);
      final before = game.state!;
      final tournament = container.read(tournamentProvider)!.toMap();
      game.resetGame();
      container.dispose();
      await Hive.close();

      Hive.init(folder.path);
      await Hive.openBox(AppConstants.settingsBox);
      phone();
      final saved = container.read(savedGameProvider)!;
      expect(saved.game, before);
      expect(saved.key, config['matchKey']);
      expect((saved.config['playerConfigs'] as List).first['type'], PlayerType.human);
      expect(container.read(challengesProvider).single.started, isTrue);
      expect(container.read(tournamentProvider)!.toMap().toString(), tournament.toString());
      expect(container.read(tournamentProvider)!.groups.first.winnerName, 'P0');
      container.read(tournamentProvider.notifier).reset();
      container.dispose();
      phone();
      expect(container.read(tournamentProvider), isNull);
      container.dispose();
    });

    testWidgets('leaving keeps the game, and Continue brings it back', (tester) async {
      await openApp(tester);
      expect(find.text('Continue'), findsNothing);
      await tester.tap(find.text('Play the computer'));
      await settle(tester, 2);
      await tester.tap(find.text('Start game'));
      await settle(tester, 2);
      expect(find.text('You need a 1 or a 6 to bring a pawn out'), findsOneWidget);

      final game = container.read(gameProvider.notifier);
      final s = game.state!;
      game.state = s.copyWith(players: [
        s.players[0].copyWith(tokens: [
          s.players[0].tokens[0].copyWith(state: TokenState.active, position: 20),
          ...s.players[0].tokens.skip(1),
        ]),
        s.players[1],
      ]);
      game.rollDice(); // a turn, so the position is saved
      for (var i = 0; i < 60 && container.read(gameProvider)!.players[0].tokens[0].position == 20; i++) {
        final now = container.read(gameProvider)!;
        if (now.movableTokenIds.contains(0) && !now.currentPlayer.isAI) game.selectToken(0);
        await tester.pump(const Duration(milliseconds: 200));
      }
      final reached = container.read(gameProvider)!.players[0].tokens[0].position;
      expect(reached, greaterThan(20));

      await leaveGame(tester);
      expect(container.read(gameProvider), isNull);
      expect(find.text('Classic game, 2 players'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await settle(tester, 2);
      expect(container.read(gameProvider)!.players[0].tokens[0].position, greaterThanOrEqualTo(reached));

      // Starting something else asks first
      await leaveGame(tester);
      await tester.tap(find.text('Play the computer'));
      await settle(tester, 2);
      await tester.tap(find.text('Start game'));
      await settle(tester, 2);
      expect(find.text('You have an unfinished game'), findsOneWidget);
      await tester.tap(find.text('Keep it'));
      await settle(tester, 2);
      expect(container.read(gameProvider), isNull);
      expect(container.read(savedGameProvider), isNotNull);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a phone call stops the clock and the bots', (tester) async {
      await openApp(tester);
      router.push('/game', extra: <String, dynamic>{
        'playerConfigs': [
          {'name': 'You', 'type': PlayerType.human},
          {'name': 'Bot 1', 'type': PlayerType.ai},
        ]
      });
      await settle(tester, 4);
      void app(List<AppLifecycleState> states) =>
          states.forEach(tester.binding.handleAppLifecycleStateChanged);
      app([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
      final before = container.read(gameProvider)!;
      await tester.pump(const Duration(minutes: 5));
      expect(container.read(gameProvider), same(before));
      container.read(gameProvider.notifier).rollDice();
      expect(container.read(gameProvider), same(before));

      app([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
      await tester.pump(const Duration(seconds: 3));
      expect(container.read(gameProvider)!.remainingTurnSeconds,
          lessThan(before.remainingTurnSeconds));
      await closeApp(tester);
    });
  });

  testWidgets('two friends play the same dice and see who won', (tester) async {
    // Asha starts one, wins, and sends it
    await openApp(tester, at: '/challenge');
    await tester.tap(find.text('Start a new challenge'));
    await settle(tester, 3);
    final seed = container.read(challengesProvider).single.seed;
    finishWith(win: true);
    await settle(tester);
    expect(find.textContaining('You finished 116 squares ahead of the bot'), findsOneWidget);
    await tester.tap(find.text('Send to a friend'));
    await settle(tester, 2);
    await tester.enterText(find.byType(TextField).last, 'Asha');
    await tester.tap(find.text('Save name'));
    await settle(tester, 2);
    expect(container.read(profileProvider).name, 'Asha');
    final fromAsha = share.sent.single;
    expect(fromAsha, contains('-Asha\n'));
    expect(fromAsha, contains('https://play.google.com/store/apps/details?id='));
    await closeApp(tester);

    // Bina pastes the whole message and loses
    await openApp(tester, at: '/challenge');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData' ? {'text': fromAsha} : null);
    await tester.tap(find.text('Paste the message'));
    await settle(tester, 2);
    expect(container.read(challengesProvider).single.seed, seed);
    expect(find.text('Asha'), findsOneWidget);
    container.read(profileProvider.notifier).rename('Bina');
    await tester.ensureVisible(find.text('Play'));
    await tester.tap(find.text('Play'));
    await settle(tester, 3);
    finishWith(win: false);
    await settle(tester);
    expect(find.textContaining('Asha was 116 squares ahead'), findsOneWidget);
    await tester.tap(find.text('Send to a friend'));
    await settle(tester, 2);
    final fromBina = share.sent.single;
    await tester.tap(find.text('Close'));
    await settle(tester, 2);
    expect(find.text('Play'), findsNothing, reason: 'one try each');
    await closeApp(tester);

    // Asha gets the answer
    phone();
    final asha = container.read(challengesProvider.notifier);
    expect(asha.join(fromAsha, myName: 'Bina'), JoinResult.added);
    asha.start(container.read(challengesProvider).single, name: 'Asha');
    asha.finish(container.read(challengesProvider).single.matchKey, 116);
    expect(asha.join(fromAsha, myName: 'Asha'), JoinResult.own);
    expect(asha.join(fromBina, myName: 'Asha'), JoinResult.updated);
    expect(container.read(challengesProvider).single.friends['Bina'], -116);
    expect(asha.join('see you at 8', myName: 'Asha'), JoinResult.notFound);
    container.dispose();
  });

  testWidgets('a borrowed board is on the table for exactly one game', (tester) async {
    await openApp(tester, at: '/shop');
    await tester.ensureVisible(find.text('Durbar'));
    await settle(tester, 1);
    await tester.tap(find.text('Durbar'));
    await settle(tester, 2);
    await tester.ensureVisible(find.text('Watch an ad to try it'));
    await tester.tap(find.text('Watch an ad to try it'));
    await settle(tester, 2);
    String board() => container.read(settingsProvider).onTable(CollectionKind.board).id;
    expect(board(), BoardThemes.royal);
    expect(container.read(ownedProvider), isNot(contains('board:royal')));
    expect(find.text('On your table for your next game'), findsOneWidget);

    // A cup has its own board, so the loan waits
    router.go('/home');
    await settle(tester, 2);
    router.push('/game', extra: container.read(cupProvider.notifier).start(name: 'You'));
    await settle(tester, 3);
    finishWith(win: true);
    await settle(tester);
    expect(board(), BoardThemes.royal);

    router.go('/home');
    await settle(tester, 2);
    router.push('/game', extra: <String, dynamic>{
      'playerConfigs': [
        {'name': 'You', 'type': PlayerType.human},
        {'name': 'Bot 1', 'type': PlayerType.ai},
      ]
    });
    await settle(tester, 3);
    finishWith(win: true);
    await settle(tester);
    expect(board(), BoardThemes.classic);
    await closeApp(tester);
  });
}

// Worked out separately from the app's code
const goldenYou = [4, 5, 4, 4, 3, 5, 1, 3, 1, 5, 4, 5];
const goldenBot = [2, 3, 2, 6, 6, 2, 1, 1, 5, 3, 5, 5];
const goldenCode = 'LUDO-3RJ0SZJM-Asha';
