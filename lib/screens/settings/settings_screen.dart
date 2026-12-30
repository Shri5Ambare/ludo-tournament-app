// lib/screens/settings/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/ads/ad_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/collection.dart';
import '../../providers/settings_provider.dart';
import '../../services/reminder_service.dart';
import '../../services/stats_service.dart';
import '../../widgets/setup/roll_style_choice.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/tap.dart';
import 'rules_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static TimeOfDay _time(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  static Future<void> _setReminder(
      BuildContext context, SettingsNotifier set, int minutes) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await set.setReminder(minutes)) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr("Allow notifications for Ludo Tournament in your phone's settings first."))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final set = ref.read(settingsProvider.notifier);
    final ads = ref.read(adServiceProvider);
    Widget toggle(String label, bool value, VoidCallback onTap) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr(label), style: AppType.body(fontSize: 17)),
          value: value,
          onChanged: (_) {
            onTap();
            feelOf(context).playTap(); // after the change, so turning it on is noticed
          },
        );

    return PageFrame(
      title: 'Settings',
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
        const SectionTitle('Language'),
        ChoiceBar(
          options: const [(Words.nepali, 'नेपाली'), (Words.english, 'English')],
          value: Words.language,
          onChanged: set.setLanguage,
        ),
        const SectionTitle('Sound and feel'),
        toggle('Sound effects', s.soundEnabled, set.toggleSound),
        toggle('Vibration', s.vibrationEnabled, set.toggleVibration),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Change the sounds'), style: AppType.body(fontSize: 17)),
          subtitle: Text(tr('A sound for each event, or your own'),
              style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/sounds')),
        ),
        const RollStyleChoice(),
        const SectionTitle('Bot speed'),
        ChoiceBar(
          options: const [(false, 'Normal'), (true, 'Fast')],
          value: s.fastBots,
          onChanged: set.setFastBots,
        ),
        const SectionTitle('Time for each turn'),
        ChoiceBar(
          options: const [(15, '15 s'), (30, '30 s'), (45, '45 s'), (60, '60 s')],
          value: s.options.turnSeconds,
          onChanged: (v) => set.setOptions(s.options.copyWith(turnSeconds: v)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(tr('Used for every new game.'),
              style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('House rules'), style: AppType.body(fontSize: 17)),
          subtitle: Text(
              RulesScreen.changes(s.options.rules) == 0
                  ? tr('Standard rules')
                  : tr('{n} changed', {'n': RulesScreen.changes(s.options.rules)}),
              style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/rules')),
        ),
        if (ref.read(reminderServiceProvider).isSupported) ...[
          const SectionTitle('Daily reminder'),
          toggle('Remind me to play', s.hasReminder,
              () => _setReminder(context, set, s.hasReminder ? -1 : SettingsNotifier.defaultReminder)),
          if (s.hasReminder)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  tr('Every day at about {time}', {
                    'time': MaterialLocalizations.of(context)
                        .formatTimeOfDay(_time(s.reminderMinutes))
                  }),
                  style: AppType.body(fontSize: 17)),
              subtitle: Text(tr('Change the time'),
                  style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: withTap(context, () async {
                final t = await showTimePicker(
                    context: context, initialTime: _time(s.reminderMinutes));
                if (t != null && context.mounted) {
                  await _setReminder(context, set, t.hour * 60 + t.minute);
                }
              }),
            ),
        ],
        const SectionTitle('Your table'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
              [for (final kind in CollectionKind.values) tr(s.inUse(kind).label)].join(', '),
              style: AppType.body(fontSize: 17)),
          subtitle: Text(tr('Change the board, pawns or die'), style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/shop')),
        ),
        // Google requires this where ad consent applies; hidden elsewhere
        ValueListenableBuilder<bool>(
          valueListenable: ads.privacyOptionsRequired,
          builder: (_, needed, __) => !needed
              ? const SizedBox.shrink()
              : ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Ad privacy choices'), style: AppType.body(fontSize: 17)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: withTap(context, ads.showPrivacyOptions),
                ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: ref.read(statsProvider).available,
          builder: (_, available, __) => available
              ? toggle('Share anonymous play statistics', s.shareStats, set.toggleShareStats)
              : const SizedBox.shrink(),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('How to play'), style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/how-to-play')),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Privacy policy'), style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: withTap(context, () => context.push('/privacy')),
        ),
        const SizedBox(height: 32),
        Text('${tr('Ludo Tournament')} 1.0.0\n${tr('Made in Kathmandu by SSiT Nexus')}',
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
      ]),
    );
  }
}
