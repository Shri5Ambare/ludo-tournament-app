// lib/widgets/setup/game_options.dart
import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/board_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_models.dart';
import '../ui/controls.dart';
import '../ui/tap.dart';
import '../ui/pawn.dart';

/// Everything about how a game is played, shared by single games and
/// tournaments.
class GameOptions {
  final String mode;
  final int turnSeconds;
  final String difficulty;
  final CustomRules rules;
  const GameOptions({
    this.mode = GameMode.classic,
    this.turnSeconds = AppConstants.defaultTurnSeconds,
    this.difficulty = AIDifficulty.medium,
    this.rules = const CustomRules(),
  });

  GameOptions copyWith(
          {String? mode, int? turnSeconds, String? difficulty, CustomRules? rules}) =>
      GameOptions(
        mode: mode ?? this.mode,
        turnSeconds: turnSeconds ?? this.turnSeconds,
        difficulty: difficulty ?? this.difficulty,
        rules: rules ?? this.rules,
      );
}

class GameOptionsForm extends StatelessWidget {
  final GameOptions value;
  final ValueChanged<GameOptions> onChanged;
  final bool showDifficulty;
  const GameOptionsForm(
      {super.key, required this.value, required this.onChanged, this.showDifficulty = true});

  @override
  Widget build(BuildContext context) {
    final changed = _rules.where((r) => r.$2(value.rules) != r.$2(const CustomRules())).length;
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
          onTap: withTap(context, () => _editRules(context)),
        ),
      ),
    ]);
  }

  static final List<(String, bool Function(CustomRules), CustomRules Function(CustomRules, bool))>
      _rules = [
    ('A 6 gives another turn', (r) => r.sixGivesExtraTurn, (r, v) => r.copyWith(sixGivesExtraTurn: v)),
    ('A 6 brings a pawn out', (r) => r.sixBringsCoinOut, (r, v) => r.copyWith(sixBringsCoinOut: v)),
    ('Stars are safe squares', (r) => r.safeZonesEnabled, (r, v) => r.copyWith(safeZonesEnabled: v)),
    ('Cutting gives another turn', (r) => r.cutGrantsExtraTurn, (r, v) => r.copyWith(cutGrantsExtraTurn: v)),
    ('Getting home gives another turn', (r) => r.homeGrantsExtraTurn, (r, v) => r.copyWith(homeGrantsExtraTurn: v)),
    ('Three 6s bring a pawn out', (r) => r.tripleSixBringsCoinOut, (r, v) => r.copyWith(tripleSixBringsCoinOut: v)),
    ('Three 6s lose the turn', (r) => r.tripleSixForfeit, (r, v) => r.copyWith(tripleSixForfeit: v)),
    ('Three 1s send your lead pawn back', (r) => r.tripleOneKillsOwn, (r, v) => r.copyWith(tripleOneKillsOwn: v)),
    ('Three 1s lose the turn', (r) => r.tripleOneSkipsTurn, (r, v) => r.copyWith(tripleOneSkipsTurn: v)),
    ('You must cut before going home', (r) => r.mustCutToEnterHomeLane, (r, v) => r.copyWith(mustCutToEnterHomeLane: v)),
    ('You must cut when you can', (r) => r.mustCutIfCuttable, (r, v) => r.copyWith(mustCutIfCuttable: v)),
  ];

  Future<void> _editRules(BuildContext context) async {
    var rules = value.rules;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cotton,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
                child: Row(children: [
                  Expanded(child: Text(tr('House rules'), style: AppType.display(fontSize: 26))),
                  TextButton(
                    onPressed: withTap(ctx, () => setSheet(() => rules = const CustomRules())),
                    child: Text(tr('Reset'),
                        style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary)),
                  ),
                ]),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final (label, read, write) in _rules)
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      title: Text(tr(label), style: AppType.body(fontSize: 16)),
                      value: read(rules),
                      onChanged: (v) {
                        feelOf(ctx).playTap();
                        setSheet(() => rules = write(rules, v));
                      },
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    onChanged(value.copyWith(rules: rules));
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
