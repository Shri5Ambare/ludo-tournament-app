// lib/screens/home/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/board_themes.dart';
import '../../providers/cup_provider.dart';
import '../../providers/missions_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/board/ludo_board_widget.dart';
import '../../widgets/common/ad_banner.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/die.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/trophy.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _crimson = Color(0xFF8E1730);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final board = BoardThemes.get(
        ref.watch(settingsProvider.select((s) => s.boardTheme)));
    final cup = ref.watch(cupProvider);
    void play(String mode) => context.push('/lobby', extra: {'mode': mode});

    return Scaffold(
      backgroundColor: AppColors.table,
      bottomNavigationBar: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Above the menu, so loading an ad never moves the buttons
          const AdBanner(padding: EdgeInsets.only(bottom: 12)),
          _menu(context, ref.watch(missionsProvider.select((m) => m.left))),
        ]),
      ),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(children: [
                    _header(context, profile.name, profile.level, profile.coins),
                    // Taller phones show more of the board
                    _hero(board, (box.maxHeight - 420).clamp(210, 400).toDouble()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Column(children: [
                        BlockButton(
                          onPressed: () => play('ai'),
                          padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
                          child: const _PlayLabel(
                            title: 'Play the computer',
                            detail: 'Against 1 to 3 bots',
                            trailing: Die(value: 6, size: 58),
                          ),
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: BlockButton(
                                  onPressed: () => play('local'),
                                  color: AppColors.cotton,
                                  padding: const EdgeInsets.all(14),
                                  child: const _PlayLabel(
                                      title: 'Pass and play',
                                      detail: '2 to 4 people, one phone'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: BlockButton(
                                  onPressed: () => play('quick'),
                                  color: AppColors.cotton,
                                  padding: const EdgeInsets.all(14),
                                  child: const _PlayLabel(
                                      title: 'Quick game',
                                      detail: 'First to 2 pawns home'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: BlockButton(
                                  onPressed: () => context.push('/cup'),
                                  color: _crimson,
                                  foreground: AppColors.cotton,
                                  padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                                  child: _PlayLabel(
                                    title: 'Weekly cup',
                                    detail: cup.won
                                        ? 'Won this week'
                                        : CupRound.all[cup.round].name,
                                    small: true,
                                    trailing: Trophy(cup.cup, size: 44),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: BlockButton(
                                  onPressed: () => context.push('/tournament/setup'),
                                  color: _crimson,
                                  foreground: AppColors.cotton,
                                  padding: const EdgeInsets.all(14),
                                  child: const _PlayLabel(
                                      title: 'Tournament',
                                      detail: '5 to 16 players'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _header(BuildContext context, String name, int level, int coins) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 0),
        child: Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/profile'),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(children: [
                  const CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.tableRaised,
                      child: Pawn(color: AppColors.redPlayer, size: 34)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body(
                                fontSize: 17, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.cotton)),
                        Text('Level $level',
                            style: AppType.body(
                                fontSize: 14, height: 1.2, color: const Color(0xFFB9D3D2))),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
          CoinCount(coins),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_rounded, color: AppColors.cotton),
          ),
        ]),
      );

  /// The player's own board, set at an angle and running off the table edge.
  Widget _hero(BoardThemeData board, double height) => SizedBox(
        height: height,
        child: ClipRect(
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              right: -height * .6,
              top: height * .1,
              width: height * 1.12,
              child: Transform.rotate(
                angle: .42,
                child: ExcludeSemantics(child: BoardPreview(theme: board)),
              ),
            ),
            Positioned(
                right: height * .27,
                bottom: height * .06,
                child: Pawn(color: AppColors.redPlayer, size: height * .27)),
            Positioned(
              left: 20,
              top: 24,
              child: Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(
                    text: 'Ludo\n',
                    style: AppType.display(
                        fontSize: height * .215, color: AppColors.cotton, height: 1),
                    children: [
                      TextSpan(
                          text: 'Tournament',
                          style: AppType.display(
                              fontSize: height * .086, color: AppColors.marigold)),
                    ],
                  ),
                  semanticsLabel: 'Ludo Tournament',
                  textScaler: TextScaler.noScaling,
                ),
              ),
            ),
          ]),
        ),
      );

  Widget _menu(BuildContext context, int missionsLeft) {
    const items = [
      ('Collection', Icons.grid_view_rounded, '/shop'),
      ('Missions', Icons.flag_rounded, '/missions'),
      ('Daily gift', Icons.card_giftcard_rounded, '/daily-reward'),
      ('Record', Icons.emoji_events_rounded, '/profile'),
      if (AppConstants.onlineEnabled) ...[
        ('Leaders', Icons.leaderboard_rounded, '/leaderboard'),
        ('Friends', Icons.group_rounded, '/friends'),
      ],
    ];
    return Container(
      color: AppColors.tableDeep,
      child: Row(children: [
        for (final (label, icon, route) in items)
          Expanded(
            child: InkWell(
              onTap: () => context.push(route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Badge(
                    isLabelVisible: route == '/missions' && missionsLeft > 0,
                    label: Text('$missionsLeft', semanticsLabel: '$missionsLeft to do'),
                    backgroundColor: AppColors.redPlayer,
                    child: Icon(icon, color: AppColors.marigold, size: 26),
                  ),
                  const SizedBox(height: 2),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(
                          fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: AppColors.cotton)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _PlayLabel extends StatelessWidget {
  final String title;
  final String detail;
  final Widget? trailing;
  final bool small;
  const _PlayLabel(
      {required this.title, required this.detail, this.trailing, this.small = false});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppType.display(fontSize: trailing == null || small ? 20 : 26, height: 1.2)),
              const SizedBox(height: 2),
              Text(detail, style: AppType.body(fontSize: 15, height: 1.25)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ]);
}
