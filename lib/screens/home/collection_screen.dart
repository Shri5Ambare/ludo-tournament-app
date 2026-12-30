// lib/screens/home/collection_screen.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/board_paths.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/board_themes.dart';
import '../../core/theme/collection.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/audio_service.dart';
import '../../services/stats_service.dart';
import '../../widgets/board/ludo_board_widget.dart';
import '../../widgets/common/ad_banner.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/die.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/tap.dart';

/// Boards, pawns and dice, bought with coins won in games.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  CollectionKind _kind = CollectionKind.board;

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    final owned = ref.watch(ownedProvider);
    final have = Collection.all.where((i) => owned.contains(i.key)).length;
    return PageFrame(
      title: 'Collection',
      actions: [CoinCount(coins), const SizedBox(width: 20)],
      bottom: const AdBanner(),
      child: LayoutBuilder(builder: (context, box) {
        const gap = 16.0, edge = 20.0;
        final target = _kind == CollectionKind.board ? 240 : 150;
        final columns = (box.maxWidth / target).ceil();
        final width = (box.maxWidth - edge * 2 - gap * (columns - 1)) / columns;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(edge),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('{n} of {all} collected', {'n': have, 'all': Collection.all.length}),
                style: AppType.body(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: have / Collection.all.length,
                minHeight: 12,
                color: AppColors.marigold,
                backgroundColor: AppColors.cottonEdge,
              ),
            ),
            const SizedBox(height: 16),
            const FreeCoinsOffer(padding: EdgeInsets.only(bottom: 16)),
            ChoiceBar(
              options: const [
                (CollectionKind.board, 'Boards'),
                (CollectionKind.pawns, 'Pawns'),
                (CollectionKind.die, 'Dice'),
              ],
              value: _kind,
              onChanged: (v) => setState(() => _kind = v),
            ),
            const SizedBox(height: 20),
            Wrap(spacing: gap, runSpacing: 24, children: [
              for (final item in Collection.of(_kind))
                SizedBox(width: width.floorToDouble(), child: _ItemTile(item: item)),
            ]),
          ]),
        );
      }),
    );
  }
}

/// A few reward videos a day for coins.
class FreeCoinsOffer extends ConsumerWidget {
  final EdgeInsets padding;
  const FreeCoinsOffer({super.key, required this.padding});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(freeCoinsProvider);
    if (left == 0) return const SizedBox.shrink();
    return RewardAdButton(
      place: 'collection',
      padding: padding,
      label: tr('Watch an ad for {n} coins', const {'n': FreeCoinsNotifier.coins}),
      detail: tr('{n} left today', {'n': left}),
      onEarned: ref.read(freeCoinsProvider.notifier).claim,
    );
  }
}

class _ItemTile extends ConsumerWidget {
  final Collectible item;
  const _ItemTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(ownedProvider).contains(item.key);
    final inUse =
        ref.watch(settingsProvider.select((s) => s.inUse(item.kind))).key == item.key;
    final borrowed =
        ref.watch(settingsProvider.select((s) => s.trials[item.kind])) == item.id;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        enableFeedback: false,
        onTap: withTap(context, () => _preview(context, item)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _picture(),
          const SizedBox(height: 10),
          Text(tr(item.label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.display(fontSize: 19)),
          const SizedBox(height: 4),
          if (borrowed)
            Text(tr('For your next game'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                    fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.primary))
          else if (inUse || mine)
            Row(children: [
              Icon(inUse ? Icons.check_circle_rounded : Icons.check_rounded,
                  size: 20, color: AppColors.success),
              const SizedBox(width: 4),
              Flexible(
                child: Text(tr(inUse ? 'In use' : 'Yours'),
                    style: AppType.body(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ])
          else
            FittedBox(
                fit: BoxFit.scaleDown,
                child: CoinCount(item.price, color: AppColors.ink)),
        ]),
      ),
    );
  }

  Widget _picture() {
    final item = this.item;
    if (item is BoardThemeData) return BoardPreview(theme: item);
    return AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: AppColors.table, borderRadius: BorderRadius.circular(14)),
        child: LayoutBuilder(builder: (_, box) {
          final w = box.maxWidth;
          return Center(
            child: item is PawnSet
                ? Pawn(color: AppColors.redPlayer, size: w * .74, set: item)
                : Die(value: 5, size: w * .78, style: item as DieStyle),
          );
        }),
      ),
    );
  }
}

Future<void> _preview(BuildContext context, Collectible item) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cotton,
      builder: (_) => _PreviewSheet(item: item),
    );

/// Shows an item on the player's own table before they spend anything.
class _PreviewSheet extends ConsumerWidget {
  final Collectible item;
  const _PreviewSheet({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    T pick<T>(CollectionKind kind) =>
        (item.kind == kind ? item : settings.inUse(kind)) as T;
    final pawns = pick<PawnSet>(CollectionKind.pawns);
    final die = pick<DieStyle>(CollectionKind.die);
    final height = MediaQuery.sizeOf(context).height;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * .86),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(children: [
            Text(tr(item.label), style: AppType.display(fontSize: 30)),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: min(height * .4, 380)),
              child: BoardPreview(
                  theme: pick<BoardThemeData>(CollectionKind.board), pawns: pawns),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                  color: AppColors.table, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                for (final color in BoardPaths.playerColors)
                  Expanded(
                    child: FittedBox(child: Pawn(color: color, size: 60, set: pawns)),
                  ),
                Expanded(child: FittedBox(child: _TryDie(style: die))),
              ]),
            ),
            const SizedBox(height: 18),
            _action(context, ref),
          ]),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, WidgetRef ref) {
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    final mine = ref.watch(ownedProvider).contains(item.key);
    final inUse = ref.watch(settingsProvider).inUse(item.kind).key == item.key;
    void use() {
      ref.read(settingsProvider.notifier).use(item);
      Navigator.pop(context);
    }

    if (inUse) return BlockButton.text('In use', onPressed: null);
    if (mine) return BlockButton.text('Use this', onPressed: use);
    final borrowed = ref.watch(settingsProvider).trials[item.kind] == item.id;
    final tryIt = borrowed
        ? Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(tr('On your table for your next game'),
                textAlign: TextAlign.center,
                style: AppType.body(
                    fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary)),
          )
        : RewardAdButton(
            place: 'try_item',
            label: tr('Watch an ad to try it'),
            detail: 'Yours for one game',
            onEarned: () {
              ref.read(statsProvider).log('item_tried', {'item': item.key});
              ref.read(settingsProvider.notifier).tryOut(item);
            },
          );
    final short = item.price - coins;
    if (short > 0) {
      return Column(children: [
        Text(
            tr('You have {n} of {price} coins. Win games or open the daily gift to get {short} more.',
                {'n': coins, 'price': item.price, 'short': short}),
            textAlign: TextAlign.center,
            style: AppType.body(fontSize: 16, color: AppColors.inkSoft)),
        tryIt,
        const FreeCoinsOffer(padding: EdgeInsets.only(top: 12)),
      ]);
    }
    return Column(children: [
      BlockButton.text(tr('Buy for {n} coins', {'n': item.price}), onPressed: () {
        if (!ref.read(ownedProvider.notifier).buy(item)) return;
        ref.read(audioServiceProvider).playCoins();
        ref.read(statsProvider).log('item_bought', {'item': item.key, 'price': item.price});
        use();
      }),
      tryIt,
    ]);
  }
}

/// A die you can roll before you buy it.
class _TryDie extends StatefulWidget {
  final DieStyle style;
  const _TryDie({required this.style});
  @override
  State<_TryDie> createState() => _TryDieState();
}

class _TryDieState extends State<_TryDie> {
  int _value = 5;
  bool _rolling = false;

  Future<void> _roll() async {
    if (_rolling) return;
    final feel = feelOf(context)..playDiceRoll();
    setState(() {
      _rolling = true;
      _value = Random().nextInt(6) + 1;
    });
    await Future.delayed(Motion.roll);
    if (!mounted) return;
    feel.playDieLanded();
    setState(() => _rolling = false);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tr('Try the die'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _roll,
          child: Die(value: _value, rolling: _rolling, size: 64, style: widget.style),
        ),
      );
}
