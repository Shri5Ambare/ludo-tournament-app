import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';

class FakeAudio implements AudioService {
  int stops = 0;
  @override
  Future<void> stopBgMusic() async => stops++;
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
  late FakeAudio audio;
  late ProviderContainer container;
  late GoRouter router;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    audio = FakeAudio();
    container = ProviderContainer(
        overrides: [audioServiceProvider.overrideWithValue(audio)]);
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

  testWidgets('back button asks first, and leaving stops the game and music',
      (tester) async {
    await pumpApp(tester);
    await openGame(tester);
    expect(find.text('30'), findsOneWidget, reason: 'turn timer is visible');

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Exit Game?'), findsOneWidget);

    await tester.tap(find.text('Exit'));
    await settle(tester);
    expect(find.text('HOME SCREEN'), findsOneWidget);
    expect(container.read(gameProvider), isNull);
    expect(audio.stops, greaterThan(0));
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
    expect(find.text('TAP TO ROLL'), findsOneWidget);

    container.read(gameProvider.notifier).resetGame();
    router.go('/home');
    await settle(tester);
  });

  testWidgets('result screen crowns the player ranked first', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: ResultScreen(results: {
        'players': [
          {'name': 'Loser', 'rank': 0, 'color': 1},
          {'name': 'Winner', 'rank': 1, 'color': 0},
        ],
        'isTournamentGame': true,
        'tournamentGroupIndex': 0,
      }),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('WINNER'), findsOneWidget);
    expect(find.text('LOSER'), findsNothing);
    expect(find.text('GROUP A RESULT'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
