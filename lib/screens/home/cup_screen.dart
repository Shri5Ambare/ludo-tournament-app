import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      days == 1 ? 'Last day' : '$days days left';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(cupProvider);
    final notifier = ref.read(cupProvider.notifier);
    final unfinished = ref.watch(savedGameProvider)?.key == notifier.matchKey;
    void play() => openMatch(
        context, ref, () => notifier.start(name: ref.read(profileProvider).name),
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
                  label: 'Watch an ad for one more chance',
                  onEarned: notifier.earnChance,
                ),
              BlockButton.text(
                  unfinished
                      ? 'Continue the ${CupRound.all[s.round].name.toLowerCase()}'
                      : s.chances == 0
                      ? 'New chances tomorrow'
                      : 'Play the ${CupRound.all[s.round].name.toLowerCase()}',
                  onPressed: s.chances == 0 && !unfinished ? null : play),
            ]),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        _banner(s, notifier.daysLeft),
        const SizedBox(height: 20),
        if (!s.won) ...[
          Text(
              'You have ${s.chances == 1 ? '1 chance' : '${s.chances} chances'} left today. Only a loss uses one up.',
              style: AppType.body(fontSize: 17, height: 1.4)),
          const SizedBox(height: 12),
        ],
        for (final (i, round) in CupRound.all.indexed) _round(s, i, round),
        const SectionTitle('Trophies'),
        Text('${s.trophies.length} of ${Cup.all.length} collected. Each cup comes round every ${Cup.all.length} weeks.',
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
                            ? 'You won it. The next cup starts on Monday.'
                            : 'Played on the ${s.cup.board.label} board. ${daysLeftText(daysLeft)}.',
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
            Text(round.name,
                style: AppType.body(fontSize: 18, height: 1.3, fontWeight: FontWeight.w800, color: ink)),
            Text('${round.detail}. ${round.goal}.',
                style: AppType.body(
                    fontSize: 15, height: 1.3, color: next ? AppColors.cotton : AppColors.inkSoft)),
          ]),
        ),
        if (done) ...[
          const SizedBox(width: 12),
          const Icon(Icons.check_rounded, color: AppColors.success, semanticLabel: 'Won'),
        ],
      ]),
    );
  }

  Widget _shelf(Cup cup, int times) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Semantics(
          label: times == 0 ? '${cup.name}, not won yet' : '${cup.name}, won ${times == 1 ? 'once' : '$times times'}',
          excludeSemantics: true,
          child: Column(children: [
            Trophy(cup, size: 76, won: times > 0),
            const SizedBox(height: 2),
            Text(times > 1 ? '${cup.place} ×$times' : cup.place,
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
