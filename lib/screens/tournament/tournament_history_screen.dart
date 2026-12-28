// lib/screens/tournament/tournament_history_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/tournament_history.dart';
import '../../widgets/ui/controls.dart';

class TournamentHistoryScreen extends StatelessWidget {
  const TournamentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final records = TournamentHistory.load();
    return PageFrame(
      title: 'Past tournaments',
      child: records.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr('None finished yet'), style: AppType.display(fontSize: 26)),
                  const SizedBox(height: 8),
                  Text(tr('Champions are listed here after the final.'),
                      textAlign: TextAlign.center,
                      style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
                  const SizedBox(height: 20),
                  BlockButton.text('New tournament',
                      onPressed: () => context.push('/tournament/setup')),
                ]),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                for (final r in records)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    leading: const Icon(Icons.emoji_events_rounded,
                        color: AppColors.marigoldDeep, size: 34),
                    title: Text(r.champion,
                        style: AppType.body(fontSize: 18, fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        '${tr('{name}, {n} players', {'name': r.name, 'n': r.playerCount})}\n'
                        '${MaterialLocalizations.of(context).formatShortDate(r.finishedAt)}',
                        style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
                  ),
              ],
            ),
    );
  }
}
