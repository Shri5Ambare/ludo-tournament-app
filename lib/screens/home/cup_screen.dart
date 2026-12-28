import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cup_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/saved_game_provider.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/trophy.dart';
import '../../widgets/ui/weave.dart';
import '../game/open_match.dart';

class CupScreen extends ConsumerWidget {
  const CupScreen({super.key});

  static String daysLeftText(int days) =>
      days == 1 ? tr('Last day') : tr('{n} days left', {'n': days});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(cupProvider);
    final notifier = ref.read(cupProvider.notifier);
    final unfinished = ref.watch(savedGameProvider)?.key == notifier.matchKey;
    void play() => openMatch(
        context, ref, () => notifier.start(name: ref.read(profileProvider).shownName),
        key: notifier.matchKey);

    return PageFrame(
      title: 'Weekly cup',
      bottom: s.won
          ? null
          : Column(mainAxisSize: MainAxisSize.min, children: [
              if (s.canEarnChance && !unfinished)
                RewardAdButton(
                  place: 'cup_chance',
                  padding: const EdgeInsets.only(bottom: 12),
                  label: tr('Watch an ad for one more chance'),
                  onEarned: notifier.earnChance,
                ),
              BlockButton.text(
                  unfinished
                      ? tr('Continue the {round}', {'round': CupRound.all[s.round].inText})
                      : s.chances == 0
                      ? 'New chances tomorrow'
                      : tr('Play the {round}', {'round': CupRound.all[s.round].inText}),
                  onPressed: s.chances == 0 && !unfinished ? null : play),
            ]),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        _banner(s, notifier.daysLeft),
        const SizedBox(height: 20),
        if (!s.won) ...[
          Text(
              s.chances == 1
                  ? tr('You have 1 chance left today. Only a loss uses one up.')
                  : tr('You have {n} chances left today. Only a loss uses one up.',
                      {'n': s.chances}),
              style: AppType.body(fontSize: 17, height: 1.4)),
          const SizedBox(height: 12),
        ],
        for (final (i, round) in CupRound.all.indexed) _round(s, i, round),
        const SectionTitle('Trophies'),
        Text(tr('{n} of {all} collected. Each cup comes round every {all} weeks.',
                {'n': s.trophies.length, 'all': Cup.all.length}),
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final columns = (box.maxWidth / 110).floor().clamp(2, 5);
          final width = box.maxWidth / columns;
          return Wrap(children: [
            for (final cup in Cup.all)
              SizedBox(width: width, child: _shelf(cup, s.trophies[cup.id] ?? 0)),
          ]);
        }),
      ]),
    );
  }

  Widget _banner(CupState s, int daysLeft) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: AppColors.table,
          child: Column(children: [
            WeaveBand(height: 18, background: s.cup.board.hem, threads: s.cup.board.threads),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
              child: Row(children: [
                Trophy(s.cup, size: 116),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.cup.name,
                        style: AppType.display(fontSize: 28, color: AppColors.cotton)),
                    const SizedBox(height: 4),
                    Text(
                        s.won
                            ? tr('You won it. The next cup starts on Monday.')
                            : tr('Played on the {board} board. {left}.', {
                                'board': tr(s.cup.board.label),
                                'left': daysLeftText(daysLeft),
                              }),
                        style: AppType.body(fontSize: 16, height: 1.35, color: AppColors.cotton)),
                    if (!s.won) ...[
                      const SizedBox(height: 8),
                      const CoinCount(CupNotifier.prize),
                    ],
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      );

  Widget _round(CupState s, int i, CupRound round) {
    final done = i < s.round, next = i == s.round;
    final ink = next ? AppColors.cotton : AppColors.ink;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: next ? AppColors.primary : done ? AppColors.lightCard : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(round.name),
                style: AppType.body(fontSize: 18, height: 1.3, fontWeight: FontWeight.w800, color: ink)),
            Text(round.detail,
                style: AppType.body(
                    fontSize: 15, height: 1.3, color: next ? AppColors.cotton : AppColors.inkSoft)),
          ]),
        ),
        if (done) ...[
          const SizedBox(width: 12),
          Icon(Icons.check_rounded, color: AppColors.success, semanticLabel: tr('Won')),
        ],
      ]),
    );
  }

  Widget _shelf(Cup cup, int times) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Semantics(
          label: switch (times) {
            0 => tr('{cup}, not won yet', {'cup': cup.name}),
            1 => tr('{cup}, won once', {'cup': cup.name}),
            _ => tr('{cup}, won {n} times', {'cup': cup.name, 'n': times}),
          },
          excludeSemantics: true,
          child: Column(children: [
            Trophy(cup, size: 76, won: times > 0),
            const SizedBox(height: 2),
            Text(times > 1 ? '${tr(cup.place)} ×${digits(times)}' : tr(cup.place),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: times > 0 ? AppColors.ink : AppColors.inkSoft)),
          ]),
        ),
      );
}
