import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../game_engine/challenge.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/saved_game_provider.dart';
import '../../services/share_service.dart';
import '../../services/stats_service.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/name_dialog.dart';
import '../game/open_match.dart';

/// Words for a score. "63 squares ahead" or "12 squares behind".
String challengeScore(int score) {
  final n = score.abs();
  final where = score >= 0 ? 'ahead' : 'behind';
  return n == 1 ? tr('1 square $where') : tr('{n} squares $where', {'n': n});
}

/// The message a friend gets. The code sits on its own line, and the whole
/// message can be pasted into the game.
String challengeMessage(Challenge c, String? name) => [
      tr('I finished {score} of the bot in Ludo Tournament. You get the same dice and the same bot. Can you do better?',
          {'score': challengeScore(c.myScore!)}),
      tr('In the game, open "Challenge a friend" and paste this message.'),
      ChallengeCode(seed: c.seed, gameMode: c.gameMode, score: c.myScore!, name: name)
          .encode(),
      tr('Get the game: {link}', {'link': AppConstants.storeLink}),
    ].join('\n\n');

/// Sends a finished challenge, asking for a name first if there is none yet.
Future<void> sendChallenge(BuildContext context, WidgetRef ref, Challenge c) async {
  final profile = ref.read(profileProvider.notifier);
  final hasName = ref.read(profileProvider).name != ProfileNotifier.noName;
  if (!hasName) {
    final name = await askForName(context, title: 'Your name, for your friend', current: '');
    if (name == null) return;
    profile.rename(name);
  }
  final name = ref.read(profileProvider).name;
  ref.read(statsProvider).log('challenge_sent', {'mode': c.gameMode});
  await ref.read(shareServiceProvider).shareText(
      challengeMessage(c, name == ProfileNotifier.noName ? null : name));
}

class ChallengeScreen extends ConsumerStatefulWidget {
  const ChallengeScreen({super.key});
  @override
  ConsumerState<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends ConsumerState<ChallengeScreen> {
  final _message = TextEditingController();
  String _mode = GameMode.quick;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text == null || !mounted) return;
    _message.text = text;
    _join();
  }

  void _join() {
    final result = ref
        .read(challengesProvider.notifier)
        .join(_message.text, myName: ref.read(profileProvider).name);
    FocusScope.of(context).unfocus();
    if (result == JoinResult.added) {
      ref.read(statsProvider).log('challenge_joined');
    }
    if (result != JoinResult.notFound) _message.clear();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(tr(switch (result) {
        JoinResult.notFound =>
          'No challenge code in that text. Copy the whole message your friend sent.',
        JoinResult.own => 'That is your own challenge. Send it to a friend.',
        JoinResult.added => 'Challenge added. Play it below.',
        JoinResult.updated => "Your friend's score is in.",
      }))));
  }

  void _play(Challenge c) => openMatch(
        context,
        ref,
        () => ref
            .read(challengesProvider.notifier)
            .start(c, name: ref.read(profileProvider).shownName),
        key: c.matchKey,
      );

  void _new() => openMatch(context, ref, () {
        final notifier = ref.read(challengesProvider.notifier);
        return notifier.start(notifier.create(_mode), name: ref.read(profileProvider).shownName);
      });

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(challengesProvider);
    final saved = ref.watch(savedGameProvider)?.key;
    return PageFrame(
      title: 'Challenge a friend',
      bottom: BlockButton.text('Start a new challenge', onPressed: _new),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
        Text(
            tr('You both play the same bot with the same dice, whenever you like. Whoever ends further ahead of the bot wins. You each get one try.'),
            style: AppType.body(fontSize: 17, height: 1.4, color: AppColors.inkSoft)),
        const SizedBox(height: 16),
        ChoiceBar(
          options: const [
            (GameMode.quick, 'Quick game'),
            (GameMode.classic, 'Classic game'),
          ],
          value: _mode,
          onChanged: (v) => setState(() => _mode = v),
        ),
        const SectionTitle('Got a challenge?'),
        TextField(
          controller: _message,
          minLines: 1,
          maxLines: 3,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _join(),
          onChanged: (_) => setState(() {}),
          style: AppType.body(fontSize: 17),
          decoration: InputDecoration(hintText: tr("Your friend's message or code")),
        ),
        const SizedBox(height: 10),
        _message.text.trim().isEmpty
            ? BlockButton.text('Paste the message',
                color: AppColors.table, icon: Icons.content_paste_rounded, onPressed: _paste)
            : BlockButton.text('Add this challenge', color: AppColors.table, onPressed: _join),
        if (all.isNotEmpty) const SectionTitle('Your challenges'),
        for (final c in all) _card(c, unfinished: saved == c.matchKey),
      ]),
    );
  }

  Widget _card(Challenge c, {required bool unfinished}) {
    final scores = [
      if (c.myScore != null) (tr(ProfileNotifier.noName), c.myScore!),
      for (final f in c.friends.entries) (f.key, f.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration:
          BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr(c.gameMode == GameMode.quick ? 'Quick game' : 'Classic game'),
            style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
        const SizedBox(height: 4),
        for (final (i, (name, score)) in scores.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              if (i == 0 && scores.length > 1) ...[
                Icon(Icons.emoji_events_rounded,
                    size: 22, color: AppColors.marigoldDeep, semanticLabel: tr('Leading')),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: Text(challengeScore(score),
                    textAlign: TextAlign.end, style: AppType.body(fontSize: 16, height: 1.3)),
              ),
            ]),
          ),
        const SizedBox(height: 10),
        if (c.myScore != null)
          BlockButton.text('Send your score',
              icon: Icons.share_rounded, onPressed: () => sendChallenge(context, ref, c))
        else if (unfinished)
          BlockButton.text('Continue', onPressed: () => _play(c))
        else if (c.started)
          Text(tr("You didn't finish your try."),
              style: AppType.body(fontSize: 16, color: AppColors.inkSoft))
        else
          BlockButton.text('Play', onPressed: () => _play(c)),
      ]),
    );
  }
}
