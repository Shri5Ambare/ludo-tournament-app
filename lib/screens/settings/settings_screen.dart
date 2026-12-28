// lib/screens/settings/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/ads/ad_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/collection.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ui/controls.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final set = ref.read(settingsProvider.notifier);
    final ads = ref.read(adServiceProvider);
    Widget toggle(String label, bool value, VoidCallback onTap) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: AppType.body(fontSize: 17)),
          value: value,
          onChanged: (_) => onTap(),
        );

    return PageFrame(
      title: 'Settings',
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
        const SectionTitle('Sound and feel'),
        toggle('Sound effects', s.soundEnabled, set.toggleSound),
        toggle('Vibration', s.vibrationEnabled, set.toggleVibration),
        const SectionTitle('Bot speed'),
        ChoiceBar(
          options: const [(false, 'Normal'), (true, 'Fast')],
          value: s.fastBots,
          onChanged: set.setFastBots,
        ),
        const SectionTitle('Time for each turn'),
        ChoiceBar(
          options: const [(15, '15 s'), (30, '30 s'), (45, '45 s'), (60, '60 s')],
          value: s.turnTimerSeconds,
          onChanged: set.setTurnTimer,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Used for new games. You can still change it before each one.',
              style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        ),
        const SectionTitle('Your table'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
              [for (final kind in CollectionKind.values) s.inUse(kind).label].join(', '),
              style: AppType.body(fontSize: 17)),
          subtitle: Text('Change the board, pawns or die', style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/shop'),
        ),
        // Google requires this where ad consent applies; hidden elsewhere
        ValueListenableBuilder<bool>(
          valueListenable: ads.privacyOptionsRequired,
          builder: (_, needed, __) => !needed
              ? const SizedBox.shrink()
              : ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Ad privacy choices', style: AppType.body(fontSize: 17)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: ads.showPrivacyOptions,
                ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Privacy policy', style: AppType.body(fontSize: 17)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/privacy'),
        ),
        const SizedBox(height: 32),
        Text('Ludo Tournament 1.0.0\nMade in Kathmandu by SSiT Nexus',
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
      ]),
    );
  }
}
