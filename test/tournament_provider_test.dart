import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/models/tournament_model.dart';
import 'package:ludo_tournament_app/providers/tournament_provider.dart';

void main() {
  test('every group winner reaches the finals, and bots stay bots', () {
    for (var count = 5; count <= 16; count++) {
      final t = TournamentNotifier()
        ..createTournament(
          name: 'Cup',
          playerNames: List.generate(count, (i) => 'P$i'),
          type: TournamentType.offline,
        );
      final winners = t.state!.groups.map((g) => g.players.last).toList();
      // Finish the groups out of order
      for (final g in t.state!.groups.reversed.toList()) {
        t.completeGroupGame(g.groupIndex, g.players.last.name);
      }
      final s = t.state!;
      expect(s.currentRound, 2);
      expect(s.isGroupStageComplete, isTrue);
      expect(s.roundWinners.map((p) => (p.name, p.isBot)),
          winners.map((p) => (p.name, p.isBot)));
    }
  });

  test('people are spread across groups and bot-only matches can be skipped', () {
    final t = TournamentNotifier()
      ..createTournament(
        name: 'Cup',
        playerNames: ['Asha', 'Bot 1', 'Bot 2', 'Bot 3', 'Bot 4', 'Bina'],
        botIndexes: {1, 2, 3, 4},
        type: TournamentType.offline,
      );
    final groups = t.state!.groups;
    expect(groups.map((g) => g.players.length), [4, 4]);
    expect(groups.map((g) => g.players.where((p) => !p.isBot).single.name),
        ['Asha', 'Bina']);
    t.playBotMatch(groupIndex: 0);
    t.playBotMatch(groupIndex: 1);
    t.playBotMatch();
    expect(t.state!.isComplete, isTrue);
    expect(t.state!.roundWinners.map((p) => p.name), contains(t.state!.champion!.name));
  });

  test('two players with the same name stay distinct', () {
    final names = TournamentState.buildGroups(['Ram', 'Ram', 'Sita', 'Hari', 'Ram'])
        .expand((g) => g.players.map((p) => p.name));
    expect(names.toSet().length, names.length);
  });
}
