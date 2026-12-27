// lib/screens/game/result_screen.dart
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/ads/ad_service.dart';
import '../../core/constants/board_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/weave.dart';

class ResultScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> results;
  const ResultScreen({super.key, required this.results});

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  bool _doubled = false;

  bool get _isTournament => widget.results['isTournamentGame'] as bool? ?? false;
  bool get _isFinals => widget.results['isFinals'] as bool? ?? false;
  int get _coins => widget.results['coins'] as int? ?? 0;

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
      if (mounted && !MediaQuery.disableAnimationsOf(context)) _confetti.play();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Color _color(Map p) => BoardPaths.playerColors[p['color'] as int? ?? 0];

  Future<void> _doubleCoins() async {
    final earned = await ref.read(adServiceProvider).showRewarded();
    if (!earned || !mounted) return;
    ref.read(profileProvider.notifier).addCoins(_coins);
    setState(() => _doubled = true);
  }

  @override
  Widget build(BuildContext context) {
    final winner = _ranking.isEmpty ? null : _ranking.first;
    final group = widget.results['tournamentGroupIndex'] as int? ?? 0;
    final subtitle = _isFinals
        ? 'Tournament champion'
        : _isTournament
            ? 'Wins group ${String.fromCharCode(65 + group)} and goes to the final'
            : 'Wins the game';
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
                    if (winner != null) _winner(winner, subtitle),
                    const SizedBox(height: 20),
                    for (final p in _ranking.skip(1)) _row(p),
                    if (_coins > 0) _reward(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: _isTournament
                    ? BlockButton.text('Back to the bracket',
                        onPressed: () => context.go('/tournament/bracket'))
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

  Widget _winner(Map p, String subtitle) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
          color: AppColors.cotton,
          child: Column(children: [
            const WeaveBand(height: 22),
            const SizedBox(height: 18),
            Pawn(color: _color(p), size: 148),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(p['name'] as String? ?? '',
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
            child: Text('${_rankOf(p) == 99 ? _ranking.length : p['rank']}',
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
    final ads = ref.read(adServiceProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('You earned ',
              style: AppType.body(fontSize: 17, color: AppColors.cotton)),
          CoinCount(_doubled ? _coins * 2 : _coins),
        ]),
        if (!_doubled)
          ValueListenableBuilder<bool>(
            valueListenable: ads.rewardedReady,
            builder: (_, ready, __) => !ready
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: BlockButton.text('Watch an ad to double it',
                        color: AppColors.cotton,
                        icon: Icons.play_circle_fill_rounded,
                        onPressed: _doubleCoins),
                  ),
          ),
      ]),
    );
  }
}
