import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/cup_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/missions_provider.dart';
import 'package:ludo_tournament_app/providers/profile_provider.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/core/theme/collection.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/cup_screen.dart';
import 'package:ludo_tournament_app/screens/home/daily_reward_screen.dart';
import 'package:ludo_tournament_app/screens/home/home_screen.dart';
import 'package:ludo_tournament_app/screens/home/leaderboard_screen.dart';
import 'package:ludo_tournament_app/screens/home/missions_screen.dart';
import 'package:ludo_tournament_app/screens/home/collection_screen.dart';
import 'package:ludo_tournament_app/screens/settings/how_to_play_screen.dart';
import 'package:ludo_tournament_app/screens/settings/rules_screen.dart';
import 'package:ludo_tournament_app/screens/settings/sounds_screen.dart';
import 'package:ludo_tournament_app/screens/settings/privacy_screen.dart';
import 'package:ludo_tournament_app/screens/settings/profile_screen.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
import 'package:ludo_tournament_app/screens/social/challenge_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_bracket_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_history_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_setup_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/services/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAudio implements AudioService {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class FakeAds implements AdService {
  @override
  final ValueNotifier<bool> isReady = ValueNotifier(false);
  @override
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(true);
  @override
  final ValueNotifier<bool> rewardedReady = ValueNotifier(true);
  bool watchToTheEnd = true;
  @override
  Future<bool> showRewarded() async => watchToTheEnd;
  @override
  Future<void> refresh() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeOnline implements SupabaseService {
  @override
  Future<List<LeaderboardEntry>> fetchGlobalLeaderboard({int limit = 20}) async => [
        LeaderboardEntry(rank: 1, userId: 'a', username: 'Asha Shrestha Maharjan',
            avatarEmoji: '', wins: 1240, weeklyWins: 0, level: 12),
      ];
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _longName = 'Purushottam Kr';

void main() {
  final screens = <String, Widget>{
    'home': const HomeScreen(),
    'lobby': const GameLobbyScreen(config: {'mode': 'ai'}),
    'game': const GameScreen(config: {
      'playerConfigs': [
        {'name': _longName, 'type': PlayerType.human},
        {'name': _longName, 'type': PlayerType.human},
        {'name': _longName, 'type': PlayerType.human},
        {'name': _longName, 'type': PlayerType.human},
      ]
    }),
    'result': const ResultScreen(results: {
      'players': [
        {'name': 'Loser', 'rank': 0, 'color': 1},
        {'name': _longName, 'rank': 1, 'color': 0},
      ],
      'coins': 100,
      'adCoins': 100,
    }),
    'cup result': ResultScreen(results: {
      'players': const [
        {'name': 'Asmita', 'rank': 1, 'color': 2},
        {'name': _longName, 'rank': 2, 'color': 0},
      ],
      'adCoins': 100,
      'missionBonus': true,
      'cup': CupResult(cup: Cup.all[5], round: CupRound.all[1], through: false, wonCup: false, chances: 2),
      'missions': const [
        MissionProgress(Mission(MissionKind.topTwo, 1, 90, 'Come first or second against 3 bots'), 1),
        MissionProgress(Mission(MissionKind.six, 15, 60, 'Roll 15 sixes'), 9),
      ],
    }),
    'cup won': ResultScreen(results: {
      'players': const [
        {'name': _longName, 'rank': 1, 'color': 0},
        {'name': 'Asmita', 'rank': 2, 'color': 2},
      ],
      'coins': 100,
      'adCoins': 100,
      'cup': CupResult(cup: Cup.all[5], round: CupRound.all[3], through: true, wonCup: true, chances: 2),
    }),
    'missions': const MissionsScreen(),
    'challenge': const ChallengeScreen(),
    'how to play': const HowToPlayScreen(),
    'house rules': const RulesScreen(),
    'sounds': const SoundsScreen(),
    'cup': const CupScreen(),
    'daily gift': const DailyRewardScreen(),
    'collection': const CollectionScreen(),
    'leaders': const LeaderboardScreen(),
    'profile': const ProfileScreen(),
    'settings': const SettingsScreen(),
    'privacy': const PrivacyScreen(),
    'tournament setup': const TournamentSetupScreen(),
    'bracket': const TournamentBracketScreen(tournamentId: ''),
    'history': const TournamentHistoryScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final (size, scale) in [(const Size(360, 640), 1.3), (const Size(412, 915), 1.0), (const Size(800, 1280), 1.0)]) {
      testWidgets('$name fits ${size.width.toInt()}x${size.height.toInt()} at ${scale}x text',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final container = ProviderContainer(overrides: [
          audioServiceProvider.overrideWithValue(FakeAudio()),
          supabaseServiceProvider.overrideWithValue(FakeOnline()),
          adServiceProvider.overrideWithValue(FakeAds()),
        ]);
        addTearDown(container.dispose);
        container.read(tournamentProvider.notifier).createTournament(
              name: 'A very long cup name here',
              playerNames: List.generate(16, (i) => '$_longName$i'),
              type: TournamentType.offline,
            );
        await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.theme, home: screen),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        if (name == 'result') {
          expect(find.text('Winner'), findsOneWidget);
          expect(tester.getTopLeft(find.text(_longName)).dy,
              lessThan(tester.getTopLeft(find.text('Loser')).dy));
        }
        container.read(gameProvider.notifier).resetGame();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }

  test('the daily gift grows, resets after a gap, and restarts after a week', () {
    final today = DateTime(2026, 3, 10, 9);
    final yesterday = DateTime(2026, 3, 9, 23);
    expect(DailyGift.claimedDays(0, null, today), 0);
    expect(DailyGift.claimedDays(3, yesterday, today), 3);
    expect(DailyGift.claimedDays(3, DateTime(2026, 3, 8), today), 0);
    expect(DailyGift.claimedDays(7, yesterday, today), 0);
    expect(DailyGift.claimedDays(7, today, today), 7);
  });

  group('collection', () {
    test('has 28 different items, one free of each kind', () {
      expect(Collection.all, hasLength(28));
      expect(Collection.all.map((i) => i.key).toSet(), hasLength(28));
      for (final kind in CollectionKind.values) {
        final items = Collection.of(kind);
        expect(items.where((i) => i.price == 0), hasLength(1));
        expect(items.where((i) => i.price > 0).every((i) => i.price >= 200 && i.price <= 3000), isTrue);
      }
    });

    test('items are paid for once, and only when affordable', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final owned = container.read(ownedProvider.notifier);
      final bells = PawnSet.get('bell');
      expect(owned.buy(bells), isFalse, reason: 'starts with 200 coins');
      container.read(profileProvider.notifier).addCoins(500);
      expect(owned.buy(bells), isTrue);
      expect(owned.buy(bells), isTrue);
      expect(container.read(profileProvider).coins, 100);
      expect(container.read(ownedProvider), contains('pawns:bell'));
    });

    test('each item is used in its own slot', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final settings = container.read(settingsProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      for (final item in Collection.all) {
        await settings.use(item);
        expect(container.read(settingsProvider).inUse(item.kind).key, item.key);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pawnSet'), PawnSet.all.last.id);
      expect(prefs.getString('dieStyle'), DieStyle.all.last.id);
    });

    for (final (size, scale) in [(const Size(360, 640), 1.3), (const Size(412, 915), 1.0), (const Size(800, 1280), 1.0)]) {
      testWidgets('every tab and preview fits ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final container = ProviderContainer(
            overrides: [adServiceProvider.overrideWithValue(FakeAds())]);
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(theme: AppTheme.theme, home: const CollectionScreen())));
        for (final (tab, kind) in [('Boards', CollectionKind.board), ('Pawns', CollectionKind.pawns), ('Dice', CollectionKind.die)]) {
          await tester.ensureVisible(find.text(tab));
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          for (final item in Collection.of(kind)) {
            await tester.ensureVisible(find.text(item.label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(item.label));
            await tester.pumpAndSettle();
            expect(find.text(item.label), findsNWidgets(2), reason: 'preview is open');
            expect(tester.takeException(), isNull);
            Navigator.of(tester.element(find.text(item.label).last)).pop();
            await tester.pumpAndSettle();
          }
        }
      });
    }

    testWidgets('nothing is bought until the preview is confirmed', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
          overrides: [adServiceProvider.overrideWithValue(FakeAds())]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.theme, home: const CollectionScreen())));
      expect(find.text('3 of 28 collected'), findsOneWidget);
      await tester.tap(find.text('Pawns'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marbles'));
      await tester.pumpAndSettle();
      expect(find.textContaining('to get 100 more'), findsOneWidget);

      // The offer in the preview updates it on the spot
      final offer = find.text('Watch an ad for 100 coins').last;
      await tester.ensureVisible(offer);
      await tester.tap(offer);
      await tester.pumpAndSettle();
      expect(container.read(profileProvider).coins, 300);
      await tester.ensureVisible(find.text('Buy for 300 coins'));
      await tester.tap(find.text('Buy for 300 coins'));
      await tester.pumpAndSettle();
      expect(container.read(profileProvider).coins, 0);
      expect(container.read(settingsProvider).pawnSet, 'marble');
      expect(find.text('4 of 28 collected'), findsOneWidget);
    });
  });

  group('reward ads', () {
    late FakeAds ads;
    late ProviderContainer container;
    int coins() => container.read(profileProvider).coins;

    Future<void> open(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ads = FakeAds();
      container = ProviderContainer(
          overrides: [adServiceProvider.overrideWithValue(ads)]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.theme, home: screen)));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets('a loss offers coins once, and only for a finished video', (tester) async {
      await open(tester, const ResultScreen(results: {
        'players': [
          {'name': 'Bot 1', 'rank': 1, 'color': 2},
          {'name': 'You', 'rank': 2, 'color': 0},
        ],
        'coins': 0,
        'adCoins': 100,
      }));
      final offer = find.text('Watch an ad for 100 coins');
      ads.watchToTheEnd = false;
      await tester.tap(offer);
      await tester.pump();
      expect(coins(), 200);

      ads.watchToTheEnd = true;
      await tester.tap(offer);
      await tester.pump();
      await tester.pump();
      expect(coins(), 300);
      expect(offer, findsNothing);
      await close(tester);
    });

    testWidgets('no offer appears when no ad is available', (tester) async {
      await open(tester, const CollectionScreen());
      expect(find.text('Watch an ad for 100 coins'), findsOneWidget);
      ads.rewardedReady.value = false;
      await tester.pump();
      expect(find.text('Watch an ad for 100 coins'), findsNothing);
    });

    testWidgets('free coins run out after three a day', (tester) async {
      await open(tester, const CollectionScreen());
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Watch an ad for 100 coins'));
        await tester.pump();
        await tester.pump();
      }
      expect(coins(), 500);
      expect(find.text('Watch an ad for 100 coins'), findsNothing);
    });

    testWidgets('a missed day can be rescued, and the gift doubled', (tester) async {
      final now = DateTime.now();
      final missed = DateTime(now.year, now.month, now.day - 2);
      SharedPreferences.setMockInitialValues({
        'loginStreak': 3,
        'lastClaimDate': missed.toIso8601String().substring(0, 10),
      });
      await open(tester, const DailyRewardScreen());
      expect(find.text('Take 50 coins'), findsOneWidget);
      await tester.tap(find.text('Watch an ad to keep your 3-day streak'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take 125 coins'));
      await tester.pumpAndSettle();
      expect(coins(), 325);
      await tester.scrollUntilVisible(find.text('Watch an ad for 125 more'), 200);
      await tester.tap(find.text('Watch an ad for 125 more'));
      await tester.pumpAndSettle();
      expect(coins(), 450);
      expect(find.text('Watch an ad for 125 more'), findsNothing);
      expect((await SharedPreferences.getInstance()).getInt('loginStreak'), 4);
    });
  });

  test('a streak can be rescued only after missing exactly one day', () {
    final now = DateTime(2026, 3, 10, 9);
    expect(DailyGift.rescuable(4, DateTime(2026, 3, 8), now), 4);
    expect(DailyGift.rescuable(4, DateTime(2026, 3, 9), now), 0);
    expect(DailyGift.rescuable(4, DateTime(2026, 3, 7), now), 0);
    expect(DailyGift.rescuable(7, DateTime(2026, 3, 8), now), 0);
  });
}
