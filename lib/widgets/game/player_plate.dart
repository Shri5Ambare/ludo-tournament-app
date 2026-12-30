// lib/widgets/game/player_plate.dart
import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_models.dart';
import '../ui/die.dart';
import '../ui/pawn.dart';

/// A player's corner of the table. The die is handed to whoever's turn it is,
/// and the whole plate is the roll button.
class PlayerPlate extends StatelessWidget {
  static const double height = 76;

  final Player player;
  final bool active;
  final bool mirrored; // right-hand corners read right to left
  final int dieValue;
  final bool rolling;
  final double pace;
  final double? timeLeft; // 0..1, null when no one is being timed
  final int secondsLeft;
  final VoidCallback? onRoll;
  final ValueChanged<Offset>? onSwipe; // how fast, when the die can be thrown
  final Key? dieKey;
  final bool dieAway; // it is out on the board
  final bool homeClosed; // must cut a pawn before going home

  const PlayerPlate({
    super.key,
    required this.player,
    required this.active,
    required this.mirrored,
    required this.dieValue,
    required this.rolling,
    this.pace = 1,
    required this.timeLeft,
    required this.secondsLeft,
    required this.onRoll,
    this.onSwipe,
    this.dieKey,
    this.dieAway = false,
    this.homeClosed = false,
  });

  @override
  Widget build(BuildContext context) {
    final hurry = timeLeft != null && secondsLeft <= 10;
    final status = player.hasFinished
        ? tr('Place {n}', {'n': player.rank})
        : hurry
            ? tr('{n} s left', {'n': secondsLeft})
            : null;
    final children = [
      SizedBox(
        width: 44,
        height: 44,
        child: CustomPaint(
          foregroundPainter: _TimeRing(timeLeft, hurry),
          child: DecoratedBox(
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? AppColors.lightCard : AppColors.table),
            child: Center(child: Pawn(color: player.color, size: 33)),
          ),
        ),
      ),
      const SizedBox(width: 7),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment:
              mirrored ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: active ? AppColors.ink : AppColors.cotton)),
            const SizedBox(height: 3),
            if (status != null)
              Text(status,
                  style: AppType.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      color: !active
                          ? AppColors.marigold
                          : hurry
                              ? AppColors.error
                              : AppColors.inkSoft))
            else
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (homeClosed)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(Icons.lock_rounded,
                            size: 16,
                            color: active ? AppColors.marigoldDeep : AppColors.marigold,
                            semanticLabel: tr('Must cut a pawn before going home')),
                      ),
                    _HomeCount(player: player, onLight: active),
                  ])),
          ],
        ),
      ),
      if (active) _dieSlot(),
    ];
    final ready = onRoll != null;
    return Semantics(
      button: ready,
      label: ready ? tr('Roll the die, {name}', {'name': player.name}) : null,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new, (r) => r.onTap = onRoll),
          if (onSwipe != null)
            PanGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                    PanGestureRecognizer.new,
                    (r) => r
                      // Quicker than the scroll view around the board
                      ..gestureSettings = const DeviceGestureSettings(touchSlop: 6)
                      ..onEnd = (d) => onSwipe!(d.velocity.pixelsPerSecond)),
        },
        // Changes at once: a fade would leave the name unreadable halfway
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.cotton : AppColors.tableRaised,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                width: 3,
                color: ready
                    ? AppColors.marigold
                    : active
                        ? player.color
                        : Colors.transparent),
          ),
          child: Row(children: mirrored ? children.reversed.toList() : children),
        ),
      ),
    );
  }

  Widget _dieSlot() => Semantics(
        label: rolling || dieValue == 0 ? null : tr('Die shows {n}', {'n': dieValue}),
        child: Opacity(
            key: dieKey,
            opacity: dieAway ? 0 : 1,
            child: Die(value: dieValue, rolling: rolling && !dieAway, pace: pace, size: 52)),
      );
}

/// One dot per pawn that must get home, filled as they arrive.
class _HomeCount extends StatelessWidget {
  final Player player;
  final bool onLight;
  const _HomeCount({required this.player, required this.onLight});

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('{n} of {all} pawns home',
            {'n': player.finishedTokenCount, 'all': player.tokensToWin}),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < player.tokensToWin; i++)
            Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < player.finishedTokenCount
                    ? (onLight ? player.color : AppColors.lighten(player.color, .25))
                    : Colors.transparent,
                border: Border.all(
                    width: 2,
                    color: onLight ? AppColors.inkSoft : const Color(0xFF9CC2C3)),
              ),
            ),
        ]),
      );
}

class _TimeRing extends CustomPainter {
  final double? left;
  final bool hurry;
  _TimeRing(this.left, this.hurry);

  @override
  void paint(Canvas canvas, Size size) {
    if (left == null) return;
    canvas.drawArc(
        (Offset.zero & size).deflate(2),
        -pi / 2,
        2 * pi * left!,
        false,
        Paint()
          ..color = hurry ? AppColors.error : AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(_TimeRing old) => old.left != left || old.hurry != hurry;
}
