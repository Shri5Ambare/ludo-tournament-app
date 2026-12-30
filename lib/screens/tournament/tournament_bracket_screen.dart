// lib/screens/tournament/tournament_bracket_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/board_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_models.dart';
import '../../models/tournament_model.dart';
import '../../providers/tournament_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/weave.dart';
import '../../providers/saved_game_provider.dart';
import '../game/open_match.dart';
import '../../widgets/ui/tap.dart';

class TournamentBracketScreen extends ConsumerWidget {
  final String tournamentId;
  const TournamentBracketScreen({super.key, required this.tournamentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tournamentProvider);
    if (t == null) {
      return PageFrame(
        title: 'Tournament',
        onBack: () => context.go('/home'),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('No tournament in progress'), style: AppType.display(fontSize: 24)),
              const SizedBox(height: 16),
              BlockButton.text('Set one up',
                  onPressed: () => context.go('/tournament/setup')),
            ]),
          ),
        ),
      );
    }
    final played = t.groups.where((g) => g.isComplete).length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/home');
      },
      child: Scaffold(
        backgroundColor: AppColors.table,
        appBar: AppBar(
          backgroundColor: AppColors.table,
          title: Text(t.name),
          leading: BackButton(onPressed: withTap(context, () => context.go('/home'))),
          actions: [
            if (!t.isComplete)
              TextButton(
                onPressed: withTap(context, () => _end(context, ref)),
                child: Text(tr('End it'),
                    style: AppType.body(
                        fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.cotton)),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _final(context, ref, t),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Expanded(
                    child: Text(tr('Groups'),
                        style: AppType.display(fontSize: 24, color: AppColors.cotton))),
                Text(tr('{n} of {all} played', {'n': played, 'all': t.groups.length}),
                    style: AppType.body(fontSize: 15, color: const Color(0xFFB9D3D2))),
              ]),
            ),
            for (final g in t.groups) _group(context, ref, t, g),
          ],
        )),
      ),
    );
  }

  static bool _hasPeople(List<TournamentPlayer> players) => players.any((p) => !p.isBot);

  static String _key(TournamentState t, int? group) =>
      'tournament:${t.id}:${group ?? 'final'}';

  void _play(BuildContext context, WidgetRef ref, TournamentState t, List<TournamentPlayer> players,
      Map<String, dynamic> extra) {
    // The person sits bottom left when there is only one
    final ordered = [...players]
      ..sort((a, b) => (a.isBot ? 1 : 0).compareTo(b.isBot ? 1 : 0));
    final key = _key(t, extra['tournamentGroupIndex'] as int?);
    openMatch(context, ref, key: key, () => {
      'matchKey': key,
      'playerConfigs': [
        for (final p in ordered)
          {
            'name': p.name,
            'type': p.isBot ? PlayerType.ai : PlayerType.human,
            'difficulty': t.botDifficulty,
          }
      ],
      'gameMode': t.gameMode,
      'turnTimerSeconds': t.turnTimerSeconds,
      'customRules': t.customRules,
      ...extra,
    });
  }

  Widget _final(BuildContext context, WidgetRef ref, TournamentState t) {
    final champion = t.champion;
    final ready = t.currentRound == 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: ColoredBox(
        color: AppColors.cotton,
        child: Column(children: [
          const WeaveBand(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(children: [
              if (champion != null) ...[
                const Icon(Icons.emoji_events_rounded, size: 84, color: AppColors.marigoldDeep),
                Text(champion.name,
                    textAlign: TextAlign.center, style: AppType.display(fontSize: 38)),
                Text(tr('Champion of {name}', {'name': t.name}),
                    style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
                const SizedBox(height: 16),
                BlockButton.text('New tournament', onPressed: () {
                  ref.read(tournamentProvider.notifier).reset();
                  context.go('/home');
                  context.push('/tournament/setup');
                }),
              ] else ...[
                Text(tr('The final'), style: AppType.display(fontSize: 28)),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final g in t.groups)
                      Expanded(
                        child: Column(children: [
                          Opacity(
                            opacity: g.isComplete ? 1 : .25,
                            child: Pawn(
                                color: BoardPaths.playerColors[g.groupIndex % 4], size: 52),
                          ),
                          Text(g.winnerName ?? tr('Winner of {letter}', {'letter': _letter(g)}),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(
                                  fontSize: 14,
                                  height: 1.2,
                                  fontWeight: g.isComplete ? FontWeight.w800 : FontWeight.w400,
                                  color: g.isComplete ? AppColors.ink : AppColors.inkSoft)),
                        ]),
                      ),
                  ],
                ),
                if (ready) ...[
                  const SizedBox(height: 16),
                  _hasPeople(t.roundWinners)
                      ? BlockButton.text('Play the final',
                          onPressed: () => _play(context, ref, t, t.roundWinners, {'isFinals': true}))
                      : BlockButton.text('Bots only: see who wins',
                          onPressed: () => ref.read(tournamentProvider.notifier).playBotMatch()),
                ],
              ],
            ]),
          ),
          const WeaveBand(height: 20),
        ]),
      ),
    );
  }

  static String _letter(TournamentGroup g) => groupLetter(g.groupIndex);

  Widget _group(BuildContext context, WidgetRef ref, TournamentState t, TournamentGroup g) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.tableRaised, borderRadius: BorderRadius.circular(18)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 44,
          child: Text(_letter(g),
              style: AppType.display(fontSize: 40, color: AppColors.marigold, height: 1)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in g.players)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Icon(p.isBot ? Icons.smart_toy_rounded : Icons.person_rounded,
                      size: 18, color: const Color(0xFFB9D3D2)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                            fontSize: 16,
                            fontWeight: p.name == g.winnerName ? FontWeight.w800 : FontWeight.w400,
                            color: g.isComplete && p.name != g.winnerName
                                ? const Color(0xFFA5C6C7)
                                : AppColors.cotton)),
                  ),
                  if (p.name == g.winnerName) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.emoji_events_rounded, size: 20, color: AppColors.marigold),
                  ],
                ]),
              ),
          ]),
        ),
        if (!g.isComplete)
          SizedBox(
            width: 104,
            child: _hasPeople(g.players)
                ? BlockButton.text('Play',
                    onPressed: () =>
                        _play(context, ref, t, g.players, {'tournamentGroupIndex': g.groupIndex}))
                : BlockButton.text('Skip',
                    color: AppColors.cotton,
                    onPressed: () => ref
                        .read(tournamentProvider.notifier)
                        .playBotMatch(groupIndex: g.groupIndex)),
          ),
      ]),
    );
  }

  Future<void> _end(BuildContext context, WidgetRef ref) async {
    final end = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('End this tournament?')),
        content: Text(tr('Results so far will be lost.')),
        actions: [
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, false)),
              child: Text(tr('Keep it'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, true)),
              child: Text(tr('End it'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.error))),
        ],
      ),
    );
    if (end != true || !context.mounted) return;
    final saved = ref.read(savedGameProvider);
    if (saved?.key?.startsWith('tournament:') ?? false) {
      ref.read(savedGameProvider.notifier).clear();
    }
    context.go('/home');
    ref.read(tournamentProvider.notifier).reset();
  }
}
