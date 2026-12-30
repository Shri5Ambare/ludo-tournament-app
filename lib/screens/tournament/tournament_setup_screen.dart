// lib/screens/tournament/tournament_setup_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/tournament_model.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tournament_provider.dart';
import '../../widgets/setup/game_options.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/tap.dart';

class TournamentSetupScreen extends ConsumerStatefulWidget {
  const TournamentSetupScreen({super.key});
  @override
  ConsumerState<TournamentSetupScreen> createState() => _TournamentSetupScreenState();
}

class _TournamentSetupScreenState extends ConsumerState<TournamentSetupScreen> {
  static const int _max = AppConstants.maxTournamentPlayers;
  static const int _min = AppConstants.minTournamentPlayers;

  final _title = TextEditingController(text: tr('Friday cup'));
  late final List<TextEditingController> _names = List.generate(
      _max,
      (i) => TextEditingController(
          text: i == 0 ? ref.read(profileProvider).shownName : tr('Bot {n}', {'n': i})));
  final List<bool> _isBot = List.generate(_max, (i) => i > 0);
  int _count = 8;
  late GameOptions _options =
      GameOptions(turnSeconds: ref.read(settingsProvider).turnTimerSeconds);

  @override
  void dispose() {
    _title.dispose();
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  int get _groups => (_count / AppConstants.playersPerGroup).ceil();

  void _setBot(int i, bool bot) => setState(() {
        String label(bool b) => b ? tr('Bot {n}', {'n': i}) : tr('Player {n}', {'n': i + 1});
        if (_names[i].text == label(_isBot[i])) _names[i].text = label(bot);
        _isBot[i] = bot;
      });

  void _start() {
    ref.read(tournamentProvider.notifier).createTournament(
          name: _title.text.trim().isEmpty ? tr('Tournament') : _title.text.trim(),
          playerNames: [
            for (var i = 0; i < _count; i++)
              _names[i].text.trim().isEmpty ? tr('Player {n}', {'n': i + 1}) : _names[i].text.trim()
          ],
          botIndexes: {
            for (var i = 0; i < _count; i++)
              if (_isBot[i]) i
          },
          type: TournamentType.offline,
          gameMode: _options.mode,
          turnTimerSeconds: _options.turnSeconds,
          botDifficulty: _options.difficulty,
          customRules: _options.rules,
        );
    context.push('/tournament/bracket');
  }

  @override
  Widget build(BuildContext context) {
    final empty = _groups * AppConstants.playersPerGroup - _count;
    return PageFrame(
      title: 'New tournament',
      actions: [
        IconButton(
          tooltip: tr('Past tournaments'),
          icon: const Icon(Icons.history_rounded),
          onPressed: withTap(context, () => context.push('/tournament/history')),
        ),
      ],
      bottom: BlockButton.text('Draw the groups', onPressed: _start),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionTitle('Name'),
          TextField(
            controller: _title,
            maxLength: 24,
            textCapitalization: TextCapitalization.sentences,
            style: AppType.body(fontSize: 17, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(counterText: ''),
          ),
          const SectionTitle('Players'),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _step('Remove a player', Icons.remove_rounded,
                _count > _min ? () => setState(() => _count--) : null),
            SizedBox(
              width: 110,
              child: Text(digits(_count),
                  textAlign: TextAlign.center,
                  style: AppType.display(fontSize: 56, height: 1.1)),
            ),
            _step('Add a player', Icons.add_rounded,
                _count < _max ? () => setState(() => _count++) : null),
          ]),
          Text(
            [
              tr('{n} groups of 4. Each group winner plays the final.', {'n': _groups}),
              if (empty == 1) tr('1 extra bot fills the empty seat.'),
              if (empty > 1) tr('{n} extra bots fill the empty seats.', {'n': empty}),
            ].join(' '),
            textAlign: TextAlign.center,
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _count; i++)
            SeatRow(
              key: ValueKey(i),
              name: _names[i],
              note: digits(i + 1),
              isBot: _isBot[i],
              onBotChanged: i == 0 ? null : (v) => _setBot(i, v),
            ),
          GameOptionsForm(value: _options, onChanged: (v) => setState(() => _options = v)),
        ],
      ),
    );
  }

  Widget _step(String tip, IconData icon, VoidCallback? onTap) => IconButton.filled(
        tooltip: tr(tip),
        onPressed: withTap(context, onTap),
        icon: Icon(icon, size: 28),
        style: IconButton.styleFrom(
            minimumSize: const Size(56, 56),
            backgroundColor: AppColors.table,
            foregroundColor: AppColors.cotton,
            disabledBackgroundColor: AppColors.lightCard),
      );
}
