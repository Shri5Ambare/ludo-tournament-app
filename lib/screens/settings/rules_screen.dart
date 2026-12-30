// lib/screens/settings/rules_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_models.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/tap.dart';

/// The player's house rules, one set for every game they start.
class RulesScreen extends ConsumerWidget {
  const RulesScreen({super.key});

  /// How many rules differ from the standard game.
  static int changes(CustomRules rules) {
    final mine = rules.toJson(), standard = const CustomRules().toJson();
    // The three switches for coming out are one choice on this page
    const comingOut = {'oneBringsCoinOut', 'sixBringsCoinOut', 'anyBringsCoinOut'};
    return mine.keys.where((k) => !comingOut.contains(k) && mine[k] != standard[k]).length +
        (_out(rules) == _Out.six ? 0 : 1);
  }

  static _Out _out(CustomRules r) => r.anyBringsCoinOut
      ? _Out.any
      : !r.oneBringsCoinOut
          ? _Out.six
          : r.sixBringsCoinOut
              ? _Out.oneOrSix
              : _Out.one;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(settingsProvider.select((s) => s.options));
    final r = options.rules;
    void set(CustomRules rules) =>
        ref.read(settingsProvider.notifier).setOptions(options.copyWith(rules: rules));
    Widget rule(String label, bool value, CustomRules Function(bool) write,
            {bool enabled = true, String? note}) =>
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr(label), style: AppType.body(fontSize: 17, height: 1.3)),
          subtitle: note == null
              ? null
              : Text(tr(note),
                  style: AppType.body(fontSize: 15, height: 1.3, color: AppColors.inkSoft)),
          value: value && enabled,
          onChanged: !enabled
              ? null
              : (v) {
                  feelOf(context).playTap();
                  set(write(v));
                },
        );
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(tr(text), style: AppType.body(fontSize: 17, height: 1.3)),
        );

    return PageFrame(
      title: 'House rules',
      actions: [
        TextButton(
          onPressed: changes(r) == 0 ? null : withTap(context, () => set(const CustomRules())),
          child: Text(tr('Reset'),
              style: AppType.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: changes(r) == 0 ? const Color(0xFF7FA5A5) : AppColors.cotton)),
        ),
        const SizedBox(width: 8),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        Text(
            tr('Every new game uses these rules: against bots, pass and play, tournaments and the weekly cup. Friend challenges keep the standard rules, so both of you play the same game.'),
            style: AppType.body(fontSize: 16, height: 1.4, color: AppColors.inkSoft)),
        const SectionTitle('Bringing pawns out'),
        label('Number that brings a pawn out'),
        ChoiceBar(
          options: const [
            (_Out.six, 'Only 6'),
            (_Out.oneOrSix, '1 or 6'),
            (_Out.one, 'Only 1'),
            (_Out.any, 'Any'),
          ],
          value: _out(r),
          onChanged: (v) => set(r.copyWith(
            anyBringsCoinOut: v == _Out.any,
            oneBringsCoinOut: v != _Out.six,
            sixBringsCoinOut: v != _Out.one,
          )),
        ),
        label('Pawns already out at the start'),
        ChoiceBar(
          options: [for (var i = 0; i <= 4; i++) (i, digits(i))],
          value: r.startPawnsOut,
          onChanged: (v) => set(r.copyWith(startPawnsOut: v)),
        ),
        const SizedBox(height: 6),
        rule('Three 6s bring a pawn out', r.tripleSixBringsCoinOut,
            (v) => r.copyWith(tripleSixBringsCoinOut: v)),
        const SectionTitle('Another turn'),
        rule('A 6 gives another turn', r.sixGivesExtraTurn, (v) => r.copyWith(sixGivesExtraTurn: v)),
        rule('A 1 gives another turn', r.oneGivesExtraTurn, (v) => r.copyWith(oneGivesExtraTurn: v)),
        rule('Cutting gives another turn', r.cutGrantsExtraTurn,
            (v) => r.copyWith(cutGrantsExtraTurn: v), enabled: r.cutsEnabled),
        rule('Getting home gives another turn', r.homeGrantsExtraTurn,
            (v) => r.copyWith(homeGrantsExtraTurn: v)),
        const SectionTitle('Cutting and safety'),
        rule('Pawns can be cut', r.cutsEnabled, (v) => r.copyWith(cutsEnabled: v)),
        rule('Stars are safe squares', r.safeZonesEnabled,
            (v) => r.copyWith(safeZonesEnabled: v), enabled: r.cutsEnabled),
        rule("Two pawns together can't be cut", r.pairsAreSafe || r.pairsBlock,
            (v) => r.copyWith(pairsAreSafe: v),
            enabled: r.cutsEnabled && !r.pairsBlock, note: 'A shield marks them.'),
        rule('Two pawns together block the road', r.pairsBlock, (v) => r.copyWith(pairsBlock: v),
            note: 'A barrier shows that nobody else can pass.'),
        rule('You must cut when you can', r.mustCutIfCuttable,
            (v) => r.copyWith(mustCutIfCuttable: v), enabled: r.cutsEnabled),
        rule('You must cut before going home', r.mustCutToEnterHomeLane,
            (v) => r.copyWith(mustCutToEnterHomeLane: v),
            enabled: r.cutsEnabled,
            note: 'A locked gate closes your home lane until you cut a pawn.'),
        const SectionTitle('Bad luck'),
        rule('Three 6s lose the turn', r.tripleSixForfeit, (v) => r.copyWith(tripleSixForfeit: v)),
        rule('Three 1s send your lead pawn back', r.tripleOneKillsOwn,
            (v) => r.copyWith(tripleOneKillsOwn: v)),
        rule('Three 1s lose the turn', r.tripleOneSkipsTurn, (v) => r.copyWith(tripleOneSkipsTurn: v)),
        const SectionTitle('Getting home'),
        rule('You need the exact number to get home', r.exactHome, (v) => r.copyWith(exactHome: v)),
        rule('The game ends with the first winner', r.endAtFirstWin, (v) => r.copyWith(endAtFirstWin: v)),
      ]),
    );
  }
}

enum _Out { oneOrSix, six, one, any }
