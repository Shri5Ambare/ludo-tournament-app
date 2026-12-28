import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/die.dart';
import '../../widgets/ui/pawn.dart';

/// The standard rules, in the order a new player meets them.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget icon(IconData i, Color c) => Icon(i, size: 40, color: c);
    final rules = <(Widget, String, String)>[
      (
        const Die(value: 6, size: 52),
        'Get out of the yard',
        'You need a 1 or a 6 to bring a pawn out. With any other number, your turn passes.'
      ),
      (
        const Pawn(color: AppColors.redPlayer, size: 52),
        'Go all the way round',
        'Tap the die, then tap the pawn you want to move. Pawns follow the path, then turn up the lane of their own colour.'
      ),
      (
        const Pawn(color: AppColors.bluePlayer, size: 52),
        'Cut other pawns',
        'Land on a square with an opponent’s pawn and it goes back to its yard. You get another roll.'
      ),
      (
        icon(Icons.star_rounded, AppColors.table),
        'Rest on a star',
        'Pawns on stars and starting squares can’t be cut.'
      ),
      (
        icon(Icons.home_rounded, AppColors.success),
        'Get home',
        'You need the exact number to reach the middle. Bring all 4 pawns home to win, or 2 in a quick game. Each one home gives another roll.'
      ),
      (
        const Die(value: 1, size: 52),
        'Three in a row',
        'A 6 gives another roll, and three 6s bring out one more pawn. Three 1s send your leading pawn back to the yard.'
      ),
    ];
    return PageFrame(
      title: 'How to play',
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        for (final (picture, title, text) in rules)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 60, child: ExcludeSemantics(child: Center(child: picture))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(title), style: AppType.display(fontSize: 21)),
                  const SizedBox(height: 2),
                  Text(tr(text), style: AppType.body(fontSize: 17, height: 1.4)),
                ]),
              ),
            ]),
          ),
        Text(tr('House rules can change some of this. You choose them before each game.'),
            style: AppType.body(fontSize: 15, height: 1.4, color: AppColors.inkSoft)),
      ]),
    );
  }
}
