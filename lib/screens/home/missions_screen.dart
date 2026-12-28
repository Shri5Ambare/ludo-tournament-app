import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/missions_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/common/ad_banner.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/mission_row.dart';

class MissionsScreen extends ConsumerWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(missionsProvider);
    final notifier = ref.read(missionsProvider.notifier);
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    final choosing = today.swap == SwapState.choosing && !today.allDone;
    return PageFrame(
      title: 'Missions',
      actions: [CoinCount(coins), const SizedBox(width: 20)],
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        const AdBanner(padding: EdgeInsets.only(bottom: 12)),
        BlockButton.text(today.allDone ? 'Play anyway' : 'Play the computer',
            onPressed: () => context.push('/lobby', extra: {'mode': 'ai'})),
      ]),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
        Text(
            tr(choosing
                ? 'Tap the mission you want to change.'
                : 'Three new ones every day. Games against bots count once you finish them.'),
            style: AppType.body(
                fontSize: 17,
                height: 1.4,
                fontWeight: choosing ? FontWeight.w800 : FontWeight.w400,
                color: choosing ? AppColors.ink : AppColors.inkSoft)),
        const SizedBox(height: 16),
        for (final (i, m) in today.missions.indexed)
          MissionRow(m, onSwap: choosing && !m.done ? () => notifier.swap(i) : null),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: Text(
                tr(today.allDone ? 'All three done. New ones tomorrow.' : 'Extra for finishing all three'),
                style: AppType.body(fontSize: 17, height: 1.35)),
          ),
          const SizedBox(width: 12),
          if (today.allDone)
            Icon(Icons.check_rounded, color: AppColors.success, semanticLabel: tr('Collected'))
          else
            const CoinCount(MissionsNotifier.bonus, color: AppColors.ink),
        ]),
        if (today.swap == SwapState.offered && !today.allDone)
          RewardAdButton(
            place: 'mission_swap',
            padding: const EdgeInsets.only(top: 24),
            label: tr('Watch an ad to change a mission'),
            detail: 'Once a day',
            onEarned: notifier.earnSwap,
          ),
      ]),
    );
  }
}
