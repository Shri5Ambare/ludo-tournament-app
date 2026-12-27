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
}
