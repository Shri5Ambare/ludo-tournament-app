// lib/screens/game/result_screen.dart
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/board_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/cup_provider.dart';
import '../../providers/missions_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/audio_service.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/mission_row.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/trophy.dart';
import '../../widgets/ui/weave.dart';
import '../social/challenge_screen.dart';

class ResultScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> results;
  const ResultScreen({super.key, required this.results});

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  bool _watched = false;

  bool get _isTournament => widget.results['isTournamentGame'] as bool? ?? false;
  bool get _isFinals => widget.results['isFinals'] as bool? ?? false;
  late final Challenge? _challenge = ref
      .read(challengesProvider.notifier)
      .find(widget.results['challenge'] as String?);
  CupResult? get _cup => widget.results['cup'] as CupResult?;
  List<MissionProgress> get _missions =>
      widget.results['missions'] as List<MissionProgress>? ?? const [];
  int get _coins => widget.results['coins'] as int? ?? 0;
  /// One person played bots and didn't win or go through.
  bool get _lost => _coins == 0 && _adCoins > 0 && !(_cup?.through ?? false);
  int get _adCoins => widget.results['adCoins'] as int? ?? 0;

  /// A rank of 0 means "didn't finish", so it sorts last rather than first.
  static int _rankOf(Map p) {
    final rank = p['rank'] as int? ?? 0;
    return rank > 0 ? rank : 99;
  }

  late final List<Map> _ranking = [
    ...((widget.results['players'] as List?)?.cast<Map>() ?? const <Map>[])
  ]..sort((a, b) => _rankOf(a).compareTo(_rankOf(b)));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_coins > 0 || (_cup?.wonCup ?? false) || _missions.any((m) => m.done)) {
        ref.read(audioServiceProvider).playCoins();
      }
      if (!_lost && !MediaQuery.disableAnimationsOf(context)) _confetti.play();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Color _color(Map p) => BoardPaths.playerColors[p['color'] as int? ?? 0];

  @override
  Widget build(BuildContext context) {
    final winner = _ranking.isEmpty ? null : _ranking.first;
    final group = widget.results['tournamentGroupIndex'] as int? ?? 0;
    final subtitle = _isFinals
        ? tr('Tournament champion')
        : _isTournament
            ? tr('Winner of group {letter}, through to the final', {'letter': groupLetter(group)})
            : tr('Winner');
    return PopScope(
      canPop: !_isTournament,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/tournament/bracket');
      },
      child: Scaffold(
        backgroundColor: AppColors.table,
        body: SafeArea(
          child: Stack(alignment: Alignment.topCenter, children: [
            Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                  children: [
                    if (_cup?.wonCup ?? false)
                      _trophy(_cup!)
                    else if (winner != null)
                      _winner(winner, subtitle),
                    if (_cup != null) _cupLine(_cup!),
                    if (_challenge != null) _headline(_challengeText(_challenge)),
                    const SizedBox(height: 20),
                    for (final p in _ranking.skip(1)) _row(p),
                    if (_coins + _adCoins > 0) _reward(),
                    if (_missions.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 24, bottom: 10),
                        child: Text(tr("Today's missions"),
                            style: AppType.display(fontSize: 21, color: AppColors.cotton)),
                      ),
                      for (final m in _missions) MissionRow(m, onTable: true),
                      if (widget.results['missionBonus'] as bool? ?? false)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(children: [
                            Expanded(
                              child: Text(tr('All three done today'),
                                  style: AppType.body(
                                      fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.marigold)),
                            ),
                            const CoinCount(MissionsNotifier.bonus),
                            const SizedBox(width: 16),
                          ]),
                        ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: _isTournament
                    ? BlockButton.text('Back to the bracket',
                        onPressed: () => context.go('/tournament/bracket'))
                    : _challenge != null
                    ? Row(children: [
                        Expanded(
                            child: BlockButton.text('Close',
                                color: AppColors.tableRaised,
                                onPressed: () =>
                                    context.canPop() ? context.pop() : context.go('/home'))),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: BlockButton.text('Send to a friend',
                              icon: Icons.share_rounded,
                              onPressed: () => sendChallenge(context, ref, _challenge)),
                        ),
                      ])
                    : _cup != null
                    ? BlockButton.text('Back to the cup', onPressed: () {
                        context.go('/home');
                        context.push('/cup');
                      })
                    : Row(children: [
                        Expanded(
                            child: BlockButton.text('Home',
                                color: AppColors.tableRaised,
                                onPressed: () => context.go('/home'))),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: BlockButton.text('Play again',
                              onPressed: () => context.pushReplacement('/game',
                                  extra: widget.results['gameConfig'] ??
                                      const <String, dynamic>{})),
                        ),
                      ]),
              ),
            ]),
            ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 18,
              emissionFrequency: .05,
              gravity: .25,
              colors: BoardPaths.playerColors,
            ),
          ]),
        ),
      ),
    );
  }

  Widget _trophy(CupResult r) => _card(
        art: Trophy(r.cup, size: 190),
        title: r.cup.name,
        subtitle: tr('You won the cup and {n} coins', const {'n': CupNotifier.prize}),
      );

  Widget _cupLine(CupResult r) {
    if (r.wonCup) return const SizedBox.shrink();
    final next = CupRound.all.indexOf(r.round) + 1;
    if (r.through) {
      return _headline(
          tr("You're through to the {round}", {'round': CupRound.all[next].inText}));
    }
    final chances = switch (r.chances) {
      0 => tr('No chances left today'),
      1 => tr('1 chance left today'),
      final n => tr('{n} chances left today', {'n': n}),
    };
    return _headline('${r.round.missed} $chances');
  }

  static String _challengeText(Challenge c) {
    final mine = c.myScore ?? 0;
    final rest = switch (c.rival) {
      null => tr('Can a friend do better?'),
      (final name, final score) when mine > score => tr('You beat {name}, who was {score}.',
          {'name': name, 'score': challengeScore(score)}),
      (final name, final score) when mine < score =>
        tr('{name} was {score}.', {'name': name, 'score': challengeScore(score)}),
      (final name, _) => tr('Level with {name}.', {'name': name}),
    };
    return '${tr('You finished {score} of the bot.', {'score': challengeScore(mine)})} $rest';
  }

  Widget _headline(String text) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Text(text,
            textAlign: TextAlign.center,
            style: AppType.body(
                fontSize: 19,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: AppColors.marigold)),
      );

  Widget _winner(Map p, String subtitle) => _card(
      art: Pawn(color: _color(p), size: 148),
      title: p['name'] as String? ?? '',
      subtitle: subtitle);

  Widget _card({required Widget art, required String title, required String subtitle}) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
          color: AppColors.cotton,
          child: Column(children: [
            const WeaveBand(height: 22),
            const SizedBox(height: 18),
            art,
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display(fontSize: 40, color: AppColors.ink)),
            ),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
            const SizedBox(height: 20),
            const WeaveBand(height: 22),
          ]),
        ),
      );

  Widget _row(Map p) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
            width: 34,
            child: Text(digits(_rankOf(p) == 99 ? _ranking.length : p['rank'] as int),
                style: AppType.display(fontSize: 26, color: AppColors.marigold)),
          ),
          Pawn(color: _color(p), size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Text(p['name'] as String? ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                    fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.cotton)),
          ),
        ]),
      );

  Widget _reward() {
    final earned = _coins + (_watched ? _adCoins : 0);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(children: [
        if (earned > 0)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${tr('You earned')} ',
                style: AppType.body(fontSize: 17, color: AppColors.cotton)),
            CoinCount(earned),
          ]),
        if (!_watched && _adCoins > 0)
          RewardAdButton(
            place: _coins > 0 ? 'double_win' : 'after_loss',
            label: _coins > 0
                ? 'Watch an ad to double it'
                : tr('Watch an ad for {n} coins', {'n': _adCoins}),
            onEarned: () {
              ref.read(profileProvider.notifier).addCoins(_adCoins);
              setState(() => _watched = true);
            },
          ),
      ]),
    );
  }
}
