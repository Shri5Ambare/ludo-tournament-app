// lib/screens/settings/sounds_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/ads/ad_service.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../models/sound_event.dart';
import '../../providers/premium_provider.dart';
import '../../providers/sounds_provider.dart';
import '../../services/audio_service.dart';
import '../../services/sound_file_service.dart';
import '../../services/stats_service.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/tap.dart';

/// Choose what plays at each event. Own sound files need Premium.
class SoundsScreen extends ConsumerWidget {
  const SoundsScreen({super.key});

  static String nameOf(SoundChoice? choice) => switch (choice) {
        null => tr('Standard'),
        NoSound() => tr('No sound'),
        BuiltInSound(:final file) => tr(SoundChoice.library[file]!),
        OwnSound(:final name) => name,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choices = ref.watch(soundsProvider);
    final premium = ref.watch(premiumProvider).isActive();
    final resting = !premium && choices.values.any((c) => c is OwnSound);
    return PageFrame(
      title: 'Sounds',
      actions: [
        TextButton(
          onPressed: choices.isEmpty
              ? null
              : withTap(context, () => _reset(context, ref, choices)),
          child: Text(tr('Reset'),
              style: AppType.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: choices.isEmpty ? const Color(0xFF7FA5A5) : AppColors.cotton)),
        ),
        const SizedBox(width: 8),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        const PremiumCard(),
        if (resting)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                tr('Your own sounds are kept. They play again when you have Premium.'),
                style: AppType.body(fontSize: 16, height: 1.4, fontWeight: FontWeight.w600)),
          ),
        const SectionTitle('Choose a sound for each event'),
        for (final event in SoundEvent.values)
          _EventRow(event: event, choice: choices[event], resting: !premium && choices[event] is OwnSound),
      ]),
    );
  }

  /// Own files can't be got back, so ask before they go.
  Future<void> _reset(
      BuildContext context, WidgetRef ref, Map<SoundEvent, SoundChoice> choices) async {
    if (choices.values.any((c) => c is OwnSound)) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Use all standard sounds?')),
          content: Text(tr("Your own sounds are removed from the game. The files on your phone stay.")),
          actions: [
            TextButton(
                onPressed: withTap(ctx, () => Navigator.pop(ctx, false)),
                child: Text(tr('Keep mine'),
                    style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
            TextButton(
                onPressed: withTap(ctx, () => Navigator.pop(ctx, true)),
                child: Text(tr('Reset'),
                    style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.error))),
          ],
        ),
      );
      if (sure != true) return;
    }
    ref.read(soundsProvider.notifier).reset();
  }
}

class _EventRow extends ConsumerWidget {
  final SoundEvent event;
  final SoundChoice? choice;
  final bool resting; // an own sound waiting for Premium
  const _EventRow({required this.event, required this.choice, required this.resting});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr(event.label), style: AppType.body(fontSize: 17, fontWeight: FontWeight.w600)),
        subtitle: Text(
            resting
                ? tr('{name}, needs Premium', {'name': SoundsScreen.nameOf(choice)})
                : SoundsScreen.nameOf(choice),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(
                fontSize: 15, color: choice == null ? AppColors.inkSoft : AppColors.primary)),
        trailing: IconButton(
          tooltip: tr('Hear it: {event}', {'event': tr(event.label)}),
          icon: Icon(choice is NoSound ? Icons.volume_off_rounded : Icons.play_circle_fill_rounded),
          iconSize: 32,
          color: AppColors.primary,
          onPressed: choice is NoSound
              ? null
              : () => ref.read(audioServiceProvider).preview(event, resting ? null : choice),
        ),
        onTap: withTap(context, () => _choose(context)),
      );

  void _choose(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: AppColors.cotton,
        builder: (_) => _SoundSheet(event: event),
      );
}

/// The sounds one event can have.
class _SoundSheet extends ConsumerStatefulWidget {
  final SoundEvent event;
  const _SoundSheet({required this.event});

  @override
  ConsumerState<_SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends ConsumerState<_SoundSheet> {
  bool _choosing = false;
  String? _problem;

  void _set(SoundChoice? choice) {
    ref.read(soundsProvider.notifier).set(widget.event, choice);
    ref.read(audioServiceProvider).preview(widget.event, choice);
  }

  Future<void> _addOwn() async {
    if (_choosing) return;
    setState(() {
      _choosing = true;
      _problem = null;
    });
    String? problem;
    OwnSound? own;
    try {
      own = await ref.read(soundFileServiceProvider).choose(widget.event);
    } on SoundFileProblem catch (p) {
      problem = switch (p) {
        SoundFileProblem.tooBig => 'That file is over 10 MB. Choose a shorter sound.',
        SoundFileProblem.notSound => 'That file has no sound the game can play. Try an MP3.',
        SoundFileProblem.unreadable => "The game couldn't open that file. Try another one.",
      };
    }
    if (!mounted) return;
    setState(() {
      _choosing = false;
      _problem = problem;
    });
    if (own != null) {
      ref.read(statsProvider).log('own_sound_added', {'event': widget.event.name});
      _set(own);
    }
  }

  @override
  Widget build(BuildContext context) {
    final choice = ref.watch(soundsProvider)[widget.event];
    final premium = ref.watch(premiumProvider).isActive();
    Widget option(String label, SoundChoice? value) => _row(
        label: label, selected: choice == value, onTap: () => _set(value));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(tr(widget.event.label), style: AppType.display(fontSize: 26))),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              option(tr('Standard'), null),
              option(tr('No sound'), const NoSound()),
              for (final e in SoundChoice.library.entries)
                option(tr(e.value), BuiltInSound(e.key)),
              if (choice is OwnSound && premium)
                _row(label: choice.name, selected: true, onTap: () => _set(choice)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: BlockButton.text(
                choice is OwnSound && premium ? 'Choose another file' : 'Add your own sound',
                icon: premium ? Icons.library_music_rounded : Icons.lock_rounded,
                color: AppColors.table,
                onPressed: premium && !_choosing ? _addOwn : null),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Text(
                _problem != null
                    ? tr(_problem!)
                    : premium
                        ? tr('Choose a sound file from your phone. The first {n} seconds play. The sound stays on your phone.',
                            {'n': widget.event.longest.inSeconds})
                        : tr('Your own sounds need Premium. Get it at the top of the Sounds page.'),
                style: AppType.body(
                    fontSize: 15,
                    height: 1.4,
                    color: _problem != null ? AppColors.error : AppColors.inkSoft)),
          ),
        ]),
      ),
    );
  }

  Widget _row({required String label, required bool selected, required VoidCallback onTap}) =>
      Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: AppColors.primary),
          title: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                  fontSize: 17, fontWeight: selected ? FontWeight.w800 : FontWeight.w400)),
          onTap: onTap,
        ),
      );
}

/// What Premium gives, how long is left, and the videos that earn it.
class PremiumCard extends ConsumerWidget {
  const PremiumCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(premiumProvider);
    final active = state.isActive();
    final days = state.daysLeft();
    final ads = ref.read(adServiceProvider);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration:
          BoxDecoration(color: AppColors.table, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Premium'), style: AppType.display(fontSize: 26, color: AppColors.marigold)),
        const SizedBox(height: 4),
        Text(
            active
                ? days == 1
                    ? tr('Your own sounds are on. Premium ends within a day.')
                    : tr('Your own sounds are on. {n} days left.', {'n': days})
                : tr('Use your own sounds in the game. Watch {n} ads to get Premium for {days} days.',
                    {'n': PremiumNotifier.videos, 'days': PremiumNotifier.length.inDays}),
            style: AppType.body(fontSize: 17, height: 1.4, color: AppColors.cotton)),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < PremiumNotifier.videos; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                  i < state.watched ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 24,
                  color: AppColors.marigold),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                tr('{n} of {all} watched', {'n': state.watched, 'all': PremiumNotifier.videos}),
                style: AppType.body(fontSize: 15, color: AppColors.cotton)),
          ),
        ]),
        RewardAdButton(
          place: 'premium',
          label: active
              ? tr('Watch an ad towards {n} more days', {'n': PremiumNotifier.length.inDays})
              : tr('Watch an ad'),
          onEarned: () async {
            if (await ref.read(premiumProvider.notifier).videoWatched()) {
              ref.read(statsProvider).log('premium_earned');
            }
          },
        ),
        ValueListenableBuilder<bool>(
          valueListenable: ads.rewardedReady,
          builder: (_, ready, __) => ready
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(tr('No ad is ready now. Connect to the internet and try again soon.'),
                      style: AppType.body(fontSize: 15, height: 1.4, color: AppColors.cotton)),
                ),
        ),
      ]),
    );
  }
}
