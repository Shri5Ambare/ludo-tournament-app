import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/models/game_models.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/profile_provider.dart';
import 'package:ludo_tournament_app/core/theme/board_themes.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/daily_reward_screen.dart';
import 'package:ludo_tournament_app/screens/home/home_screen.dart';
import 'package:ludo_tournament_app/screens/home/leaderboard_screen.dart';
import 'package:ludo_tournament_app/screens/home/shop_screen.dart';
import 'package:ludo_tournament_app/screens/settings/profile_screen.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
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
    }),
    'daily gift': const DailyRewardScreen(),
    'boards': const ShopScreen(),
    'leaders': const LeaderboardScreen(),
    'profile': const ProfileScreen(),
    'settings': const SettingsScreen(),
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
          expect(find.text('Wins the game'), findsOneWidget);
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

  test('boards cost coins and are only paid for once', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final boards = container.read(ownedBoardsProvider.notifier);
    final neon = BoardThemes.get(BoardThemes.neon);
    expect(boards.buy(neon), isFalse, reason: 'starts with 200 coins');
    container.read(profileProvider.notifier).addCoins(400);
    expect(boards.buy(neon), isTrue);
    expect(boards.buy(neon), isTrue);
    expect(container.read(profileProvider).coins, 100);
  });
}
