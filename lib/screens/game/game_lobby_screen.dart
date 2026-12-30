// lib/screens/game/game_lobby_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/board_paths.dart';
import '../../models/game_models.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/setup/game_options.dart';
import '../../widgets/ui/controls.dart';
import 'open_match.dart';
import '../../widgets/ui/tap.dart';

class GameLobbyScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> config;
  const GameLobbyScreen({super.key, required this.config});

  @override
  ConsumerState<GameLobbyScreen> createState() => _GameLobbyScreenState();
}

class _GameLobbyScreenState extends ConsumerState<GameLobbyScreen> {
  late final String _mode = widget.config['mode'] as String? ?? 'ai';
  late final List<bool> _isBot = List.generate(4, (i) => i > 0 && _mode != 'local');
  late final List<TextEditingController> _names = List.generate(
      4, (i) => TextEditingController(text: _defaultName(i, _isBot[i])));
  late GameOptions _options = GameOptions(
    mode: _mode == 'quick' ? GameMode.quick : GameMode.classic,
    turnSeconds: ref.read(settingsProvider).turnTimerSeconds,
  );
  int _count = 2;

  String _defaultName(int i, bool bot) => i == 0
      ? ref.read(profileProvider).shownName
      : bot
          ? tr('Bot {n}', {'n': i})
          : tr('Player {n}', {'n': i + 1});

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  int _seat(int i) => _count == 2 ? i * 2 : i;

  void _setBot(int i, bool bot) => setState(() {
        // Swap the placeholder name, but keep one the player typed
        if (_names[i].text == _defaultName(i, _isBot[i])) {
          _names[i].text = _defaultName(i, bot);
        }
        _isBot[i] = bot;
      });

  void _start() {
    final used = <String>{};
    final players = List.generate(_count, (i) {
      final typed = _names[i].text.trim();
      var name = typed.isEmpty ? tr(BoardPaths.playerColorNames[_seat(i)]) : typed;
      if (!used.add(name)) used.add(name = '$name ${digits(i + 1)}');
      return {
        'name': name,
        'type': _isBot[i] ? PlayerType.ai : PlayerType.human,
        'difficulty': _options.difficulty,
      };
    });
    openMatch(context, ref, () => {
          'playerConfigs': players,
          'gameMode': _options.mode,
          'turnTimerSeconds': _options.turnSeconds,
          'customRules': _options.rules,
        });
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: switch (_mode) {
          'local' => 'Pass and play',
          'quick' => 'Quick game',
          _ => 'Play the computer',
        },
        actions: [
          IconButton(
              tooltip: tr('How to play'),
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: withTap(context, () => context.push('/how-to-play'))),
          const SizedBox(width: 8),
        ],
        bottom: BlockButton.text('Start game', onPressed: _start),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const SectionTitle('Players'),
            ChoiceBar(
              options: [(2, digits(2)), (3, digits(3)), (4, digits(4))],
              value: _count,
              onChanged: (v) => setState(() => _count = v),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < _count; i++)
              SeatRow(
                name: _names[i],
                seat: _seat(i),
                isBot: _isBot[i],
                onBotChanged: i == 0 ? null : (v) => _setBot(i, v),
              ),
            GameOptionsForm(
              value: _options,
              onChanged: (v) => setState(() => _options = v),
              showDifficulty: _isBot.take(_count).contains(true),
            ),
          ],
        ),
      );
}
