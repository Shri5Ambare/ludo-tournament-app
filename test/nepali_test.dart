import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';
import 'package:ludo_tournament_app/core/l10n/nepali.dart';
import 'package:ludo_tournament_app/core/l10n/words.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/core/theme/collection.dart';
import 'package:ludo_tournament_app/game_engine/game_engine.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/challenge_provider.dart';
import 'package:ludo_tournament_app/providers/cup_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/missions_provider.dart';
import 'package:ludo_tournament_app/providers/saved_game_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/collection_screen.dart';
import 'package:ludo_tournament_app/screens/home/cup_screen.dart';
import 'package:ludo_tournament_app/screens/home/daily_reward_screen.dart';
import 'package:ludo_tournament_app/screens/home/home_screen.dart';
import 'package:ludo_tournament_app/screens/home/missions_screen.dart';
import 'package:ludo_tournament_app/screens/home/splash_screen.dart';
import 'package:ludo_tournament_app/screens/settings/how_to_play_screen.dart';
import 'package:ludo_tournament_app/screens/settings/rules_screen.dart';
import 'package:ludo_tournament_app/screens/settings/sounds_screen.dart';
import 'package:ludo_tournament_app/screens/settings/profile_screen.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
import 'package:ludo_tournament_app/screens/social/challenge_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_bracket_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_history_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_setup_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds, FakeAudio;

/// Latin text that belongs in the Nepali version too.
const _allowed = ['English', 'SSiT Nexus', '1.0.0'];

/// Every piece of text on screen, with what screen readers say.
Iterable<String> _shown(WidgetTester tester) sync* {
  for (final e in find.byType(RichText, skipOffstage: false).evaluate()) {
    final w = e.widget as RichText;
    // Icons are drawn as text in their own font
    if ((w.text.style?.fontFamily ?? '').contains('Icons')) continue;
    yield w.text.toPlainText(includePlaceholders: false);
  }
  for (final e in find.byType(EditableText, skipOffstage: false).evaluate()) {
    yield (e.widget as EditableText).controller.text;
  }
  for (final e in find.byType(Semantics, skipOffstage: false).evaluate()) {
    yield (e.widget as Semantics).properties.label ?? '';
  }
  for (final e in find.byType(Tooltip, skipOffstage: false).evaluate()) {
    yield (e.widget as Tooltip).message ?? '';
  }
}

void _expectNepali(WidgetTester tester) {
  for (var text in _shown(tester).toSet()) {
    for (final a in _allowed) {
      text = text.replaceAll(a, '');
    }
    expect(text, isNot(matches(RegExp('[A-Za-z0-9{}]'))));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'language': 'ne'});
    Words.use(Words.nepali);
  });
  tearDown(() => Words.use(Words.english));

  final humans = [
    for (var i = 0; i < 4; i++) {'name': 'पुरुषोत्तम केसी', 'type': PlayerType.human}
  ];
  final screens = <String, Widget Function()>{
    'splash': () => const SplashScreen(),
    'home': () => const HomeScreen(),
    'lobby': () => const GameLobbyScreen(config: {'mode': 'ai'}),
    'pass and play': () => const GameLobbyScreen(config: {'mode': 'local'}),
    'game': () => const GameScreen(config: {}),
    'four people': () => GameScreen(config: {'playerConfigs': humans}),
    'result': () => ResultScreen(results: {
          'players': const [
            {'name': 'तपाईं', 'rank': 1, 'color': 0},
            {'name': 'अस्मिता', 'rank': 2, 'color': 2},
          ],
          'coins': 100,
          'adCoins': 100,
          'missionBonus': true,
          'missions': [for (final m in Mission.all) MissionProgress(m, 1)],
        }),
    'loss': () => const ResultScreen(results: {
          'players': [
            {'name': 'अस्मिता', 'rank': 1, 'color': 2},
            {'name': 'तपाईं', 'rank': 2, 'color': 0},
          ],
          'coins': 0,
          'adCoins': 100,
        }),
    'group result': () => const ResultScreen(
        results: {'players': [], 'isTournamentGame': true, 'tournamentGroupIndex': 2}),
    for (var i = 0; i < 4; i++)
      for (final through in [true, false])
        'cup result $i $through': () => ResultScreen(results: {
              'players': const [
                {'name': 'तपाईं', 'rank': 1, 'color': 0}
              ],
              'cup': CupResult(
                  cup: Cup.all[i],
                  round: CupRound.all[i],
                  through: through,
                  wonCup: through && i == 3,
                  chances: i),
            }),
    'challenge result': () =>
        const ResultScreen(results: {'players': [], 'challenge': 'challenge:2:quick'}),
    'challenge': () => const ChallengeScreen(),
    'missions': () => const MissionsScreen(),
    'cup': () => const CupScreen(),
    'daily gift': () => const DailyRewardScreen(),
    'collection': () => const CollectionScreen(),
    'record': () => const ProfileScreen(),
    'settings': () => const SettingsScreen(),
    'how to play': () => const HowToPlayScreen(),
    'house rules': () => const RulesScreen(),
    'sounds': () => const SoundsScreen(),
    'tournament setup': () => const TournamentSetupScreen(),
    'bracket': () => const TournamentBracketScreen(tournamentId: ''),
    'history': () => const TournamentHistoryScreen(),
  };

  ProviderContainer phone() {
    final c = ProviderContainer(overrides: [
      audioServiceProvider.overrideWithValue(FakeAudio()),
      adServiceProvider.overrideWithValue(FakeAds()),
    ]);
    addTearDown(c.dispose);
    c.read(tournamentProvider.notifier).createTournament(
        name: tr('Friday cup'),
        playerNames: [for (var i = 1; i < 7; i++) tr('Bot {n}', {'n': i})],
        botIndexes: {1, 2, 3, 4, 5},
        type: TournamentType.offline);
    final challenges = c.read(challengesProvider.notifier);
    for (final (seed, mine, friend) in [(1, 63, 71), (2, 63, 1), (3, -1, -40)]) {
      final code = challengeMessage(
          Challenge(seed: seed, gameMode: GameMode.quick, myScore: friend), 'आशा');
      challenges.join(code, myName: '');
      challenges.finish('challenge:$seed:quick', mine);
    }
    challenges.create(GameMode.classic);
    return c;
  }

  Future<void> show(WidgetTester tester, ProviderContainer c, Widget screen,
      {Size size = const Size(412, 915), double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: AppTheme.theme,
        locale: const Locale('ne'),
        supportedLocales: const [Locale('en'), Locale('ne')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final MapEntry(key: name, value: build) in screens.entries) {
    for (final (size, scale) in [(const Size(360, 640), 1.3), (const Size(412, 915), 1.0)]) {
      testWidgets('$name is all Nepali and fits ${size.width.toInt()} wide', (tester) async {
        // Without a choice yet, the splash stays and asks
        if (name == 'splash') SharedPreferences.setMockInitialValues({});
        final c = phone();
        await show(tester, c, build(), size: size, scale: scale);
        if (name == 'splash') await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        _expectNepali(tester);
        // Also what is further down the page
        final lists = find.byType(Scrollable);
        if (lists.evaluate().isNotEmpty) {
          for (var i = 0; i < 6; i++) {
            await tester.drag(lists.first, const Offset(0, -500), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 300));
            expect(tester.takeException(), isNull);
            _expectNepali(tester);
          }
        }
        c.read(gameProvider.notifier).resetGame();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }

  testWidgets('previews, dialogs and a running game are Nepali too', (tester) async {
    final c = phone();
    await show(tester, c, const CollectionScreen());
    for (final kind in ['बोर्ड', 'गोटी', 'पासा']) {
      await tester.ensureVisible(find.text(kind).first);
      await tester.tap(find.text(kind).first);
      await tester.pumpAndSettle();
      _expectNepali(tester);
    }
    await tester.ensureVisible(find.text(tr(DieStyle.all[3].label)));
    await tester.tap(find.text(tr(DieStyle.all[3].label)));
    await tester.pumpAndSettle();
    _expectNepali(tester);

    await show(tester, c, const GameLobbyScreen(config: {}));
    await tester.ensureVisible(find.text('आफ्नै नियम'));
    await tester.tap(find.text('आफ्नै नियम'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _expectNepali(tester);

    await show(tester, c, GameScreen(key: UniqueKey(), config: const {}));
    for (var i = 0; i < 60; i++) {
      c.read(gameProvider.notifier).rollDice();
      final s = c.read(gameProvider)!;
      if (s.movableTokenIds.isNotEmpty) {
        c.read(gameProvider.notifier).selectToken(s.movableTokenIds.first);
      }
      await tester.pump(const Duration(milliseconds: 400));
      _expectNepali(tester);
    }
    expect(c.read(savedGameProvider), isNotNull);
    await tester.tap(find.byTooltip('खेलबाट निस्कनुहोस्'));
    await tester.pump(const Duration(seconds: 1));
    _expectNepali(tester);
    c.read(gameProvider.notifier).resetGame();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  test('every message in a game is Nepali', () {
    final seen = <String>{};
    for (var game = 0; game < 150; game++) {
      var s = GameEngine.createInitialState(
        customRules: CustomRules(tripleSixForfeit: game.isEven),
        playerConfigs: [
          {'name': 'तपाईं', 'type': PlayerType.human},
          for (var i = 1; i < 4; i++) {'name': tr('Bot {n}', {'n': i}), 'type': PlayerType.ai},
        ],
      );
      while (!s.isFinished) {
        s = s.hasRolled
            ? GameEngine.moveToken(s, s.movableTokenIds.last)
            : GameEngine.applyDiceRoll(s, GameEngine.rollDice());
        seen.addAll(s.eventLog);
      }
    }
    expect(seen.where((l) => RegExp('[A-Za-z0-9{}]').hasMatch(l)), isEmpty);
    expect(seen.length, greaterThan(40));
  });

  test('every text used in the code has a translation, with the same parts', () {
    Set<String> parts(String s) =>
        RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]!).toSet();
    nepaliWords.forEach((en, ne) => expect(parts(ne), parts(en), reason: en));

    final call = RegExp(r'''\btr\(\s*('(?:[^'\\$]|\\.)*'|"[^"$]*")''');
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final m in call.allMatches(f.readAsStringSync())) {
        final text = m[1]!.substring(1, m[1]!.length - 1);
        if (!nepaliWords.containsKey(text)) missing.add(text);
      }
    }
    expect(missing, isEmpty);
    for (final item in Collection.all) {
      expect(nepaliWords, contains(item.label));
    }
  });

  testWidgets('the first start asks for a language, and Settings can change it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    Words.use(Words.english);
    final c = phone();
    final router = GoRouter(initialLocation: '/splash', routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
    ]);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router)));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('नेपाली'));
    await tester.pumpAndSettle();
    expect(find.text('कम्प्युटरसँग खेल'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('language'), 'ne');

    // Changing back redraws the screens underneath as well
    await tester.tap(find.byTooltip('सेटिङ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Play the computer'), findsOneWidget);
    expect(c.read(settingsProvider).language, 'en');

    router.go('/splash');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Play the computer'), findsOneWidget, reason: 'asked only once');
  });
}
