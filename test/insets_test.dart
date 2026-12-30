import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/challenge_provider.dart';
import 'package:ludo_tournament_app/providers/game_provider.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';
import 'package:ludo_tournament_app/screens/game/game_lobby_screen.dart';
import 'package:ludo_tournament_app/screens/game/game_screen.dart';
import 'package:ludo_tournament_app/screens/game/result_screen.dart';
import 'package:ludo_tournament_app/screens/home/collection_screen.dart';
import 'package:ludo_tournament_app/screens/home/cup_screen.dart';
import 'package:ludo_tournament_app/screens/home/daily_reward_screen.dart';
import 'package:ludo_tournament_app/screens/home/home_screen.dart';
import 'package:ludo_tournament_app/screens/home/missions_screen.dart';
import 'package:ludo_tournament_app/screens/settings/how_to_play_screen.dart';
import 'package:ludo_tournament_app/screens/settings/rules_screen.dart';
import 'package:ludo_tournament_app/screens/settings/sounds_screen.dart';
import 'package:ludo_tournament_app/screens/settings/profile_screen.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
import 'package:ludo_tournament_app/screens/social/challenge_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_bracket_screen.dart';
import 'package:ludo_tournament_app/screens/tournament/tournament_setup_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/widgets/board/ludo_board_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds, FakeAudio;

/// Android 15 draws apps behind the status and navigation bars, and Android 16
/// lets tablets turn sideways whatever the app asks for.
void main() {
  const top = 32.0, bottom = 48.0;
  final screens = <String, Widget>{
    'home': const HomeScreen(),
    'lobby': const GameLobbyScreen(config: {'mode': 'ai'}),
    'game': const GameScreen(config: {}),
    'result': const ResultScreen(results: {
      'players': [
        {'name': 'You', 'rank': 1, 'color': 0},
        {'name': 'Bot 1', 'rank': 2, 'color': 2},
      ],
      'coins': 100,
      'adCoins': 100,
    }),
    'gift': const DailyRewardScreen(),
    'missions': const MissionsScreen(),
    'cup': const CupScreen(),
    'challenge': const ChallengeScreen(),
    'collection': const CollectionScreen(),
    'record': const ProfileScreen(),
    'settings': const SettingsScreen(),
    'how to play': const HowToPlayScreen(),
    'house rules': const RulesScreen(),
    'sounds': const SoundsScreen(),
    'setup': const TournamentSetupScreen(),
    'bracket': const TournamentBracketScreen(tournamentId: ''),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final size in [const Size(360, 640), const Size(1280, 800)]) {
      testWidgets('$name keeps clear of the system bars at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: top, bottom: bottom);
        tester.view.viewPadding = const FakeViewPadding(top: top, bottom: bottom);
        addTearDown(tester.view.reset);
        final c = ProviderContainer(overrides: [
          audioServiceProvider.overrideWithValue(FakeAudio()),
          adServiceProvider.overrideWithValue(FakeAds()),
        ]);
        addTearDown(c.dispose);
        c.read(tournamentProvider.notifier).createTournament(
            name: 'Cup',
            playerNames: List.generate(16, (i) => 'P$i'),
            type: TournamentType.offline);
        for (var i = 0; i < 4; i++) {
          c.read(challengesProvider.notifier).create('quick');
        }
        await tester.pumpWidget(UncontrolledProviderScope(
            container: c, child: MaterialApp(theme: AppTheme.theme, home: screen)));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);

        // Scrolled to the end, the last line of text is above the bar
        final lists = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (lists.evaluate().isNotEmpty) {
          for (var i = 0; i < 8; i++) {
            await tester.drag(lists.first, const Offset(0, -600), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        expect(tester.takeException(), isNull);
        final texts = [
          for (final e in find.byType(Text).hitTestable().evaluate())
            (e.renderObject! as RenderBox).localToGlobal(Offset.zero) & e.size!
        ];
        expect(texts, isNotEmpty);
        for (final r in texts) {
          expect(r.bottom, lessThanOrEqualTo(size.height - bottom + .5));
          expect(r.top, greaterThanOrEqualTo(top - .5));
        }
        if (name == 'game') {
          final board = tester.getRect(find.byType(LudoBoardWidget));
          expect(board.top, greaterThan(top));
          expect(board.bottom, lessThan(size.height - bottom));
        }
        c.read(gameProvider.notifier).resetGame();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
