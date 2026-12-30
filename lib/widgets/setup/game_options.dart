// lib/widgets/setup/game_options.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/board_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../../screens/settings/rules_screen.dart';
import '../ui/controls.dart';
import '../ui/tap.dart';
import '../ui/pawn.dart';

/// How games are played. What is chosen here is kept for every game.
class GameOptionsForm extends ConsumerWidget {
  final bool showDifficulty;
  const GameOptionsForm({super.key, this.showDifficulty = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(settingsProvider.select((s) => s.options));
    final onChanged = ref.read(settingsProvider.notifier).setOptions;
    final changed = RulesScreen.changes(value.rules);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (showDifficulty) ...[
        const SectionTitle('Bot strength'),
        ChoiceBar(
          options: const [
            (AIDifficulty.easy, 'Easy'),
            (AIDifficulty.medium, 'Medium'),
            (AIDifficulty.hard, 'Hard'),
          ],
          value: value.difficulty,
          onChanged: (v) => onChanged(value.copyWith(difficulty: v)),
        ),
      ],
      const SectionTitle('Game type'),
      ChoiceBar(
        options: const [
          (GameMode.classic, 'Classic'),
          (GameMode.quick, 'Quick'),
          (GameMode.master, 'Master'),
        ],
        value: value.mode,
        onChanged: (v) => onChanged(value.copyWith(mode: v)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          switch (value.mode) {
            GameMode.quick =>
              tr('The first to bring {n} pawns home wins.',
                  {'n': AppConstants.quickModeTokensToWin}),
            GameMode.master => tr(
                'All 4 pawns home. You must cut when you can, and three 6s in a row lose your turn.'),
            _ => tr('Bring all 4 pawns home to win.'),
          },
          style: AppType.body(fontSize: 15, color: AppColors.inkSoft),
        ),
      ),
      const SectionTitle('Time for each turn'),
      ChoiceBar(
        options: const [(15, '15 s'), (30, '30 s'), (45, '45 s'), (60, '60 s')],
        value: value.turnSeconds,
        onChanged: (v) => onChanged(value.copyWith(turnSeconds: v)),
      ),
      const SizedBox(height: 20),
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.cottonEdge, width: 1.5)),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(tr('House rules'), style: AppType.body(fontSize: 17, fontWeight: FontWeight.w600)),
          subtitle: Text(changed == 0 ? tr('Standard rules') : tr('{n} changed', {'n': changed}),
              style: AppType.body(fontSize: 14, color: AppColors.inkSoft)),
          trailing: const Icon(Icons.tune_rounded, color: AppColors.primary),
          onTap: withTap(context, () => context.push('/rules')),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(tr('Your choices are kept for every new game.'),
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
      ),
    ]);
  }
}

/// One seat in a line-up: name it, and choose who plays it.
class SeatRow extends StatelessWidget {
  final TextEditingController name;
  final int? seat; // colours the pawn; null when seats aren't dealt yet
  final bool isBot;
  final ValueChanged<bool>? onBotChanged; // null when this seat must be a person
  final String? note;
  const SeatRow(
      {super.key, required this.name, this.seat, required this.isBot, this.onBotChanged, this.note});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          SizedBox(
            width: 44,
            child: seat != null
                ? Pawn(color: BoardPaths.playerColors[seat!], size: 42)
                : Text(note ?? '',
                    textAlign: TextAlign.center,
                    style: AppType.display(fontSize: 24, color: AppColors.primary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: name,
              maxLength: 14,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: AppType.body(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.ink),
              decoration: InputDecoration(hintText: tr('Name'), counterText: '', isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 98,
            child: onBotChanged == null
                ? Text(tr('Person'),
                    textAlign: TextAlign.center,
                    style: AppType.body(fontSize: 15, color: AppColors.inkSoft))
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(98, 48),
                      padding: EdgeInsets.zero,
                      foregroundColor: isBot ? AppColors.primary : AppColors.ink,
                      side: BorderSide(
                          width: 1.5, color: isBot ? AppColors.primary : AppColors.cottonEdge),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: withTap(context, () => onBotChanged!(!isBot)),
                    icon: Icon(isBot ? Icons.smart_toy_rounded : Icons.person_rounded, size: 18),
                    label: Text(tr(isBot ? 'Bot' : 'Person'),
                        style: AppType.body(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
          ),
        ]),
      );
}
