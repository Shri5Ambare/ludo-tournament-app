// lib/widgets/setup/roll_style_choice.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_options.dart';
import '../../providers/settings_provider.dart';
import '../ui/controls.dart';

/// Who rolls the die and how, for the person holding the phone.
class RollStyleChoice extends ConsumerWidget {
  const RollStyleChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(settingsProvider.select((s) => s.rollStyle));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Rolling the die'),
      ChoiceBar(
        options: const [
          (RollStyle.tap, 'Tap'),
          (RollStyle.swipe, 'Throw'),
          (RollStyle.auto, 'Automatic'),
        ],
        value: style,
        onChanged: ref.read(settingsProvider.notifier).setRollStyle,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          tr(switch (style) {
            RollStyle.tap => 'Tap the die or shake the phone.',
            RollStyle.swipe =>
              'Swipe the die and it rolls freely across the board. Tapping and shaking work too.',
            RollStyle.auto => 'The game rolls for you. You only choose the pawn.',
          }),
          style: AppType.body(fontSize: 15, color: AppColors.inkSoft),
        ),
      ),
    ]);
  }
}
