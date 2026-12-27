// lib/screens/home/shop_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/board_themes.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/board/ludo_board_widget.dart';
import '../../widgets/ui/controls.dart';

/// Boards to play on, bought with coins won in games.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    return PageFrame(
      title: 'Boards',
      actions: [CoinCount(coins), const SizedBox(width: 20)],
      child: LayoutBuilder(builder: (context, box) {
        const gap = 16.0, edge = 20.0;
        final columns = (box.maxWidth / 240).ceil();
        final width =
            (box.maxWidth - edge * 2 - gap * (columns - 1)) / columns;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(edge),
          child: Wrap(spacing: gap, runSpacing: 24, children: [
            for (final id in BoardThemes.all)
              SizedBox(
                  width: width.floorToDouble(),
                  child: _BoardTile(board: BoardThemes.get(id))),
          ]),
        );
      }),
    );
  }
}

class _BoardTile extends ConsumerWidget {
  final BoardThemeData board;
  const _BoardTile({required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inUse =
        ref.watch(settingsProvider.select((s) => s.boardTheme)) == board.id;
    final mine = ref.watch(ownedBoardsProvider).contains(board.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      BoardPreview(theme: board),
      const SizedBox(height: 12),
      Text(board.label, style: AppType.display(fontSize: 20)),
      const SizedBox(height: 8),
      if (inUse)
        SizedBox(
          height: 53,
          child: Row(children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success),
            const SizedBox(width: 6),
            Flexible(
              child: Text('In use',
                  style: AppType.body(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ]),
        )
      else
        BlockButton(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: mine ? AppColors.table : Colors.white,
          onPressed: () => mine
              ? ref.read(settingsProvider.notifier).setBoardTheme(board.id)
              : _buy(context, ref),
          child: Center(
            child: mine
                ? Text('Use',
                    style: AppType.body(fontSize: 17, fontWeight: FontWeight.w800))
                : CoinCount(board.price, color: AppColors.ink),
          ),
        ),
    ]);
  }

  void _buy(BuildContext context, WidgetRef ref) {
    final short = board.price - ref.read(profileProvider).coins;
    final bought = ref.read(ownedBoardsProvider.notifier).buy(board);
    if (bought) ref.read(settingsProvider.notifier).setBoardTheme(board.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(bought
              ? '${board.label} is yours, and ready for your next game.'
              : 'You need $short more coins. Win games or open the daily gift.')));
  }
}
