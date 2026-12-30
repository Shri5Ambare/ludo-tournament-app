// lib/screens/settings/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cup_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/name_dialog.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/tap.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    final trophies = ref.watch(cupProvider.select((c) => c.trophies));
    final rows = [
      ('Games against bots', digits(p.gamesPlayed)),
      ('Won', digits(p.wins)),
      ('Win rate', '${digits(p.winRate.round())}%'),
      ('Wins in a row', digits(p.winStreak)),
      ('Tournaments won', digits(p.tournamentsWon)),
      ('Weekly cups won', digits(trophies.values.fold(0, (a, b) => a + b))),
    ];
    return PageFrame(
      title: 'You',
      actions: [CoinCount(p.coins), const SizedBox(width: 20)],
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        Row(children: [
          const Pawn(color: AppColors.redPlayer, size: 84),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.shownName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display(fontSize: 34)),
              Text(tr('Level {n}', {'n': p.level}), style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
            ]),
          ),
          IconButton(
            tooltip: tr('Change your name'),
            icon: const Icon(Icons.edit_rounded, color: AppColors.primary),
            onPressed: withTap(context, () => _rename(context, ref, p.shownName)),
          ),
        ]),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: p.xp / p.xpForNextLevel,
            minHeight: 14,
            color: AppColors.marigold,
            backgroundColor: AppColors.cottonEdge,
          ),
        ),
        const SizedBox(height: 6),
        Text(tr('{n} points to level {level}',
                {'n': p.xpForNextLevel - p.xp, 'level': p.level + 1}),
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        const SectionTitle('Your record'),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(child: Text(tr(label), style: AppType.body(fontSize: 17))),
              Text(value, style: AppType.body(fontSize: 19, fontWeight: FontWeight.w800)),
            ]),
          ),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.shelves, color: AppColors.primary),
          title: Text(tr('Your trophies'), style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/cup')),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.emoji_events_rounded, color: AppColors.primary),
          title: Text(tr('Past tournaments'), style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/tournament/history')),
        ),
      ]),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, String current) async {
    final name = await askForName(context, title: 'Your name', current: current);
    if (name != null && name.trim() != current) ref.read(profileProvider.notifier).rename(name);
  }
}
