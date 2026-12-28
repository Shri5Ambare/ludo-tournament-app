// lib/screens/settings/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cup_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/pawn.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    final trophies = ref.watch(cupProvider.select((c) => c.trophies));
    final rows = [
      ('Games against bots', '${p.gamesPlayed}'),
      ('Won', '${p.wins}'),
      ('Win rate', '${p.winRate.round()}%'),
      ('Wins in a row', '${p.winStreak}'),
      ('Tournaments won', '${p.tournamentsWon}'),
      ('Weekly cups won', '${trophies.values.fold(0, (a, b) => a + b)}'),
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
              Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display(fontSize: 34)),
              Text('Level ${p.level}', style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
            ]),
          ),
          IconButton(
            tooltip: 'Change your name',
            icon: const Icon(Icons.edit_rounded, color: AppColors.primary),
            onPressed: () => _rename(context, ref, p.name),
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
        Text('${p.xpForNextLevel - p.xp} points to level ${p.level + 1}',
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        const SectionTitle('Your record'),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(child: Text(label, style: AppType.body(fontSize: 17))),
              Text(value, style: AppType.body(fontSize: 19, fontWeight: FontWeight.w800)),
            ]),
          ),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.shelves, color: AppColors.primary),
          title: Text('Your trophies', style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/cup'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.emoji_events_rounded, color: AppColors.primary),
          title: Text('Past tournaments', style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/tournament/history'),
        ),
      ]),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, String current) async {
    final field = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 14,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, field.text),
              child: Text('Save name',
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
        ],
      ),
    );
    if (name != null) ref.read(profileProvider.notifier).rename(name);
  }
}
