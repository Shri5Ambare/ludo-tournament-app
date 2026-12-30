import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/constants/board_paths.dart';
import 'package:ludo_tournament_app/core/motion.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/sound_event.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/services/haptics.dart';
import 'package:ludo_tournament_app/widgets/ui/controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Writes down what would have been heard and felt.
class RecordingAudio implements AudioService {
  final List<String> heard = [];
  final List<String> felt = [];

  @override
  dynamic noSuchMethod(Invocation i) {
    final name = '${i.memberName}'.split('"')[1];
    if (name.startsWith('play')) {
      heard.add(name);
      if (i.namedArguments[#felt] != false) felt.add(name);
    }
    return Future<void>.value();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every sound the service plays is in the app', () {
    final code = File('lib/services/audio_service.dart').readAsStringSync() +
        SoundChoice.library.keys.map((k) => "'$k'").join();
    final names = [
      ...RegExp(r"'((?:[a-z]+_)*[a-z]+)'").allMatches(code).map((m) => m[1]!)
    ].where((n) => !const ['hop', 'hop_fast'].contains(n)).toSet()
      ..addAll([
        for (var i = 1; i <= 6; i++) ...['hop_$i', 'hop_fast_$i']
      ]);
    expect(names, hasLength(greaterThan(20)));
    final files = Directory('assets/audio')
        .listSync()
        .map((f) => f.uri.pathSegments.last.replaceAll('.wav', ''))
        .toSet();
    expect(names, files, reason: 'missing or unused sound files');
  });

  test('vibration patterns are valid for Android', () {
    for (final buzz in Buzz.values) {
      final (timings, strengths) = buzz.waveform;
      expect(timings.length, strengths.length);
      for (var i = 0; i < timings.length; i++) {
        expect(timings[i], i.isEven ? greaterThanOrEqualTo(0) : greaterThanOrEqualTo(18),
            reason: '${buzz.name} step $i');
        expect(strengths[i], i.isEven ? 0 : inInclusiveRange(1, 255));
      }
    }
    expect(Buzz.hops(4).pulses, hasLength(4));
    expect(Buzz.hops(9), Buzz.hop6);
    final last = Buzz.roll.pulses.last;
    expect(last.$1 + last.$2, lessThan(Motion.roll.inMilliseconds),
        reason: 'the rattle must end before the die lands');
    final bounce = Buzz.throwDie.pulses.last;
    expect(bounce.$1 + bounce.$2, lessThan(Motion.throwDie.inMilliseconds));
  });

  test('the vibration switch turns vibration off', () async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Haptics.channel, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(Haptics.channel, null));
    final audio = AudioService()..soundEnabled = false;
    await audio.playTokenCut();
    expect(calls.single.arguments, {
      'timings': [0, 90, 60, 45],
      'strengths': [0, 255, 0, 170],
    });
    await audio.playTokenCut(felt: false);
    audio.vibrationEnabled = false;
    await audio.playTokenCut();
    audio.playDieLanded();
    expect(calls, hasLength(1));
  });

  group('in a game', () {
    late RecordingAudio audio;
    late ProviderContainer container;
    late GameNotifier game;

    setUp(() {
      audio = RecordingAudio();
      container = ProviderContainer(
          overrides: [audioServiceProvider.overrideWithValue(audio)]);
      game = container.read(gameProvider.notifier);
    });
    tearDown(() => container.dispose());

    void start({bool secondIsBot = true}) => game.initGame(playerConfigs: [
          {'name': 'Asha', 'type': PlayerType.human},
          {'name': 'Bina', 'type': secondIsBot ? PlayerType.ai : PlayerType.human},
        ]);

    testWidgets('a bot is heard but not felt, and your turn is announced', (tester) async {
      start();
      expect(audio.heard, ['playYourTurn']);
      game.rollDice();
      expect(audio.felt.last, 'playDiceRoll');
      // Keep going until the bot has had a turn and it is ours again
      for (var i = 0; i < 400; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (audio.heard.where((h) => h == 'playYourTurn').length == 2) break;
        final s = game.state!;
        if (!s.currentPlayer.isAI && !s.isBusy) {
          s.hasRolled ? game.selectToken(s.movableTokenIds.first) : game.rollDice();
        }
      }
      int count(List<String> l, String n) => l.where((h) => h == n).length;
      expect(count(audio.heard, 'playYourTurn'), 2);
      expect(count(audio.heard, 'playDiceRoll'), greaterThan(count(audio.felt, 'playDiceRoll')));
      // Every roll of ours ends in exactly one of these
      final ends = ['playSix', 'playNoMove', 'playDieLanded']
          .fold(0, (n, e) => n + count(audio.heard, e));
      expect(ends, count(audio.felt, 'playDiceRoll'));
      game.resetGame();
    });

    testWidgets('the last five seconds of your turn tick', (tester) async {
      start(secondIsBot: false);
      await tester.pump(const Duration(seconds: 24));
      expect(audio.heard, isNot(contains('playClock')));
      await tester.pump(const Duration(seconds: 5));
      expect(audio.heard.where((h) => h == 'playClock'), hasLength(5));
      game.resetGame();
    });

    testWidgets('losing to a bot does not play the winning tune', (tester) async {
      for (final (rank, tune) in [(1, 'playWin'), (2, 'playGameEnd')]) {
        game.initGame(playerConfigs: [
          {'name': 'Asha', 'type': PlayerType.human},
          for (final n in ['A', 'B', 'C']) {'name': n, 'type': PlayerType.ai},
        ]);
        Player home(Player p, int rank) => p.copyWith(rank: rank, tokens: [
              for (final t in p.tokens)
                t.copyWith(state: TokenState.finished, position: BoardPaths.finishStep)
            ]);
        final s = game.state!;
        game.state = s.copyWith(currentPlayerIndex: 2, players: [
          home(s.players[0], rank),
          rank == 2 ? home(s.players[1], 1) : s.players[1],
          s.players[2],
          s.players[3],
        ]);
        audio.heard.clear();
        game.skipToResult();
        expect(game.state!.isFinished, isTrue);
        expect(audio.heard, [tune]);
      }
    });
  });

  testWidgets('buttons click once, and a switched-off button is silent', (tester) async {
    final audio = RecordingAudio();
    final system = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (c) async {
      if (c.method == 'SystemSound.play') system.add(c);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    var pressed = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [audioServiceProvider.overrideWithValue(audio)],
      child: MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: Column(children: [
            BlockButton.text('Go', onPressed: () => pressed++),
            BlockButton.text('Stop', onPressed: null),
            ChoiceBar(options: const [(1, 'One'), (2, 'Two')], value: 1, onChanged: (_) => pressed++),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('Go'));
    await tester.tap(find.text('Stop'));
    await tester.tap(find.text('Two'));
    expect(pressed, 2);
    expect(audio.heard, ['playTap', 'playTap']);
    expect(system, isEmpty, reason: "Android's own click would double ours");
  });

  testWidgets('turning vibration on can be felt at once', (tester) async {
    SharedPreferences.setMockInitialValues({'vibrationEnabled': false, 'soundEnabled': false});
    var buzzes = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(Haptics.channel, (c) async {
      buzzes++;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(Haptics.channel, null));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(settingsProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.theme, home: const SettingsScreen())));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).vibrationEnabled, isFalse);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Vibration'));
    await tester.pumpAndSettle();
    expect(buzzes, 1);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Vibration'));
    await tester.pumpAndSettle();
    expect(buzzes, 1);
  });
}
