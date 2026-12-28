import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';

class FakeAudio implements AudioService {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

const twoHumans = {
  'playerConfigs': [
    {'name': 'Asha', 'type': PlayerType.human},
    {'name': 'Bina', 'type': PlayerType.human},
  ],
};

void main() {
  late ProviderContainer container;
  late GoRouter router;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
        overrides: [audioServiceProvider.overrideWithValue(FakeAudio())]);
    addTearDown(container.dispose);
    router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, __) => const Text('HOME SCREEN')),
      GoRoute(path: '/game', builder: (_, s) => GameScreen(config: s.extra! as Map<String, dynamic>)),
      GoRoute(path: '/result', builder: (_, __) => const Text('RESULT SCREEN')),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
  }

  Future<void> openGame(WidgetTester tester) async {
    router.push('/game', extra: twoHumans);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 600));
    }
  }

  /// Finishes the current game as if the first player had just won.
  void finishGame() {
    final notifier = container.read(gameProvider.notifier);
    final s = notifier.state!;
    notifier.state = s.copyWith(phase: GamePhase.finished, players: [
      s.players[0].copyWith(rank: 1),
      s.players[1].copyWith(rank: 2),
    ]);
  }

  testWidgets('back button asks first, and leaving stops the game',
      (tester) async {
    await pumpApp(tester);
    await openGame(tester);
    expect(find.text('Asha, tap the die'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Leave this game?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await settle(tester);
    expect(find.text('HOME SCREEN'), findsOneWidget);
    expect(container.read(gameProvider), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a second game does not jump to the previous result',
      (tester) async {
    await pumpApp(tester);
    await openGame(tester);
    finishGame();
    await settle(tester);
    expect(find.text('RESULT SCREEN'), findsOneWidget);

    router.go('/home');
    await settle(tester);
    await openGame(tester);
    await settle(tester);
    expect(find.text('RESULT SCREEN'), findsNothing);
    expect(find.text('Asha, tap the die'), findsOneWidget);

    container.read(gameProvider.notifier).resetGame();
    router.go('/home');
    await settle(tester);
  });

  testWidgets('tapping the plate rolls once, and the turn waits for the die',
      (tester) async {
    await pumpApp(tester);
    await openGame(tester);
    final plate = find.bySemanticsLabel(RegExp('Roll the die, Asha'));
    await tester.tap(plate);
    await tester.tap(plate, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    var s = container.read(gameProvider)!;
    expect(s.isRolling, isTrue);
    expect(s.lastDiceValue, inInclusiveRange(1, 6));
    expect(s.eventLog, isEmpty, reason: 'nothing happens until the die lands');

    await settle(tester);
    s = container.read(gameProvider)!;
    expect(s.isBusy, isFalse);
    expect(s.eventLog.where((e) => e.contains('rolled a')), hasLength(1));
    container.read(gameProvider.notifier).resetGame();
    router.go('/home');
    await settle(tester);
  });

  testWidgets('bots play a whole quick game on the board', (tester) async {
    await pumpApp(tester);
    router.push('/game', extra: {
      'gameMode': 'quick',
      'playerConfigs': [
        for (var i = 0; i < 4; i++) {'name': 'Bot $i', 'type': PlayerType.ai}
      ],
    });
    for (var i = 0; i < 20000 && find.text('RESULT SCREEN').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('RESULT SCREEN'), findsOneWidget);
    expect(container.read(gameProvider)!.players.map((p) => p.rank).toSet(), {1, 2, 3, 4});
  });

  testWidgets('once you finish, only bots are left and you can skip to the result',
      (tester) async {
    await pumpApp(tester);
    router.push('/game', extra: {
      'playerConfigs': [
        {'name': 'Asha', 'type': PlayerType.human},
        for (var i = 0; i < 3; i++) {'name': 'Bot $i', 'type': PlayerType.ai}
      ],
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('See results'), findsNothing);

    final notifier = container.read(gameProvider.notifier);
    final s = notifier.state!;
    notifier.state = s.copyWith(currentPlayerIndex: 1, players: [
      s.players[0].copyWith(rank: 1, tokens: [
        for (final t in s.players[0].tokens)
          t.copyWith(state: TokenState.finished, position: 58)
      ]),
      ...s.players.skip(1),
    ]);
    await tester.pump();
    expect(find.text('You finished in place 1'), findsOneWidget);
    await tester.ensureVisible(find.text('See results'));
    await tester.tap(find.text('See results'));
    await settle(tester);
    expect(find.text('RESULT SCREEN'), findsOneWidget);
    final ranks = container.read(gameProvider)!.players.map((p) => p.rank).toList();
    expect(ranks.first, 1);
    expect(ranks.toSet(), {1, 2, 3, 4});
  });

  testWidgets('fast bots finish the same turn sooner', (tester) async {
    Future<int> rollsIn10Seconds(bool fast) async {
      await pumpApp(tester);
      final notifier = container.read(gameProvider.notifier);
      notifier.initGame(fastBots: fast, playerConfigs: [
        for (var i = 0; i < 4; i++) {'name': 'Bot $i', 'type': PlayerType.ai}
      ]);
      var turns = 0;
      final sub = container.listen(gameProvider, (a, b) {
        if (b!.isRolling && !(a?.isRolling ?? false)) turns++;
      });
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      sub.close();
      notifier.resetGame();
      return turns;
    }

    final normal = await rollsIn10Seconds(false);
    final fast = await rollsIn10Seconds(true);
    expect(fast, greaterThan(normal * 1.7));
  });
}
