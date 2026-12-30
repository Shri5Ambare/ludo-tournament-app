// lib/widgets/board/ludo_board_widget.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/constants/board_paths.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/board_themes.dart';
import '../../core/theme/collection.dart';
import '../../game_engine/game_engine.dart';
import '../../models/game_models.dart';
import '../../providers/game_provider.dart';
import '../../providers/settings_provider.dart';
import '../ui/pawn.dart';
import '../ui/weave.dart';
import 'road_signs.dart';

/// How the 15x15 grid is laid out on screen, turned so that one seat is always
/// at the bottom left.
class BoardGeometry {
  static const double hem = .55; // woven border, in squares

  final double size;
  final int turns; // quarter turns anticlockwise
  BoardGeometry(this.size, {int bottomLeftSeat = 0})
      : turns = (bottomLeftSeat + 1) % 4;

  double get unit => size / (15 + hem * 2);

  /// Screen position of a point given in board squares (row, col).
  Offset at(double row, double col) {
    var r = row, c = col;
    for (var i = 0; i < turns; i++) {
      (r, c) = (15 - c, r);
    }
    return Offset((c + hem) * unit, (r + hem) * unit);
  }

  Offset cell(List<int> cell) => at(cell[0] + .5, cell[1] + .5);

  /// Middle of a pawn's resting spot in its yard, as (row, col).
  static (double, double) yardSpot(int seat, int pawn) {
    final c = BoardPaths.homeYards[seat]![pawn % 4];
    final (x, y) = LudoBoardPainter._yards[seat];
    double pull(double v, double middle) => middle + (v - middle) * .74;
    return (pull(c[0] + .5, y + 3), pull(c[1] + .5, x + 3));
  }

  /// Where a pawn stands at [position]; finished pawns gather in their corner
  /// of the centre.
  Offset pawn(Token token, int position) {
    if (position >= BoardPaths.finishStep) {
      const towardLane = [(0.0, -1.0), (-1.0, 0.0), (0.0, 1.0), (1.0, 0.0)];
      final (dr, dc) = towardLane[token.seat];
      final spread = (token.id % 4 - 1.5) * .42;
      return at(7.5 + dr * .98 + dc.abs() * spread,
          7.5 + dc * .98 + dr.abs() * spread);
    }
    if (position < 0) {
      final (row, col) = yardSpot(token.seat, token.id);
      return at(row, col);
    }
    return cell(token
        .copyWith(state: TokenState.active, position: position)
        .boardCell);
  }

  /// Which screen corner a seat is in: 0 top left, 1 top right, 2 bottom
  /// right, 3 bottom left.
  static int cornerOf(int seat, {int bottomLeftSeat = 0}) =>
      (seat - (bottomLeftSeat + 1)) % 4;
}

class LudoBoardWidget extends ConsumerStatefulWidget {
  final GameState gameState;
  final int bottomLeftSeat;
  final bool interactive;
  final String? boardId; // the player's own board unless given
  const LudoBoardWidget({
    super.key,
    required this.gameState,
    this.bottomLeftSeat = 0,
    this.interactive = true,
    this.boardId,
  });

  @override
  ConsumerState<LudoBoardWidget> createState() => _LudoBoardWidgetState();
}

class _LudoBoardWidgetState extends ConsumerState<LudoBoardWidget>
    with TickerProviderStateMixin {
  late final AnimationController _travel = AnimationController(vsync: this);
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  List<PawnMotion> _motions = const [];
  late final AnimationController _signs = AnimationController(vsync: this);
  List<SignMove> _signMoves = const [];

  bool get _choosing =>
      widget.interactive &&
      widget.gameState.phase == GamePhase.moving &&
      !widget.gameState.isBusy &&
      !widget.gameState.currentPlayer.isAI;

  @override
  void didUpdateWidget(LudoBoardWidget old) {
    super.didUpdateWidget(old);
    final motions = Motion.between(old.gameState, widget.gameState);
    if (motions.isNotEmpty && !MediaQuery.disableAnimationsOf(context)) {
      _motions = motions;
      _travel.duration = Motion.total(motions);
      _travel.forward(from: 0);
    }
    final signs = SignMove.between(old.gameState, widget.gameState, motions);
    if (signs.isNotEmpty && !MediaQuery.disableAnimationsOf(context)) {
      _signMoves = signs;
      _signs.duration =
          signs.map((m) => m.start + SignMove.length).reduce((a, b) => a > b ? a : b);
      _signs.forward(from: 0);
    }
    if (_choosing && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!_choosing && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    _pulse.dispose();
    _signs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(
        settingsProvider.select((s) => s.onTable(CollectionKind.board))) as BoardThemeData;
    final theme = widget.boardId == null ? mine : BoardThemes.get(widget.boardId!);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final g = BoardGeometry(box.maxWidth, bottomLeftSeat: widget.bottomLeftSeat);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: LudoBoardPainter(
                    theme: theme,
                    turns: g.turns,
                    showStars: widget.gameState.customRules.safeZonesEnabled,
                  ),
                ),
              ),
            ),
            if (_hasGates)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _signs,
                  builder: (_, __) => CustomPaint(painter: GatePainter(g, _gates())),
                ),
              ),
            Positioned.fill(
              child: AnimatedBuilder(
                animation: Listenable.merge([_travel, _pulse]),
                builder: (_, __) => _buildPawns(g),
              ),
            ),
            if (_hasPairs)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_travel, _signs]),
                    builder: (_, __) => CustomPaint(painter: PairPainter(g, _pairs(g))),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  CustomRules get _rules => widget.gameState.customRules;
  bool get _hasGates => _rules.mustCutToEnterHomeLane && _rules.cutsEnabled;
  bool get _hasPairs => _rules.pairsBlock || (_rules.pairsAreSafe && _rules.cutsEnabled);

  double _signProgress(SignMove m) => !_signs.isAnimating
      ? 1
      : (((_signs.duration! * _signs.value - m.start).inMicroseconds) /
              SignMove.length.inMicroseconds)
          .clamp(0.0, 1.0);

  /// Every gate that is shut, being knocked on, or just opening.
  List<Gate> _gates() => [
        for (final p in widget.gameState.players)
          if (GameEngine.homeClosed(p, _rules))
            Gate(p.seat, knock: [
              for (final m in _signMoves)
                if (m.kind == SignKind.gateKnock && m.place == p.seat) _signProgress(m)
            ].fold(1, min))
          else
            for (final m in _signMoves)
              if (m.kind == SignKind.gateOpens && m.place == p.seat && _signProgress(m) < 1)
                Gate(p.seat, open: _signProgress(m))
      ];

  List<PairSign> _pairs(BoardGeometry g) {
    final signs = <PairSign>[];
    for (final p in widget.gameState.players) {
      if (p.hasWon) continue;
      final standing = <int, Token>{};
      for (final t in p.tokens) {
        if (!t.isActive || t.position >= BoardPaths.homeLaneStart || _motionOf(t) != null) continue;
        final first = standing.putIfAbsent(t.position, () => t);
        if (first.id == t.id || signs.any((s) => s.token == first)) continue;
        final square = (t.position + BoardPaths.playerStartIndex[p.seat]) % 52;
        signs.add(PairSign(first, g.pawn(t, t.position),
            blocks: _rules.pairsBlock,
            bump: [
              for (final m in _signMoves)
                if (m.kind == SignKind.pairBump && m.place == square) _signProgress(m)
            ].fold(1, min)));
      }
    }
    return signs;
  }

  Widget _buildPawns(BoardGeometry g) {
    final s = widget.gameState;
    final pawns = <({double depth, Widget child})>[];
    final targets = <Widget>[];

    // Pawns at rest share squares; travelling ones don't push others aside
    final resting = <String, List<Token>>{};
    for (final p in s.players) {
      for (final t in p.tokens) {
        if (_motionOf(t) == null && !t.isFinished && !t.isAtHome) {
          resting.putIfAbsent(t.boardCell.join(','), () => []).add(t);
        }
      }
    }

    for (final p in s.players) {
      for (final t in p.tokens) {
        final canMove = _choosing &&
            p.index == s.currentPlayerIndex &&
            s.movableTokenIds.contains(t.id);
        final motion = _motionOf(t);
        var scale = t.isFinished && motion == null ? .62 : 1.0;
        var lift = 0.0;
        Offset at;
        if (motion != null) {
          (at, lift) = _travelling(g, t, motion);
        } else {
          at = g.pawn(t, t.isAtHome ? -1 : t.position);
          final group = t.isFinished || t.isAtHome
              ? const <Token>[]
              : resting[t.boardCell.join(',')]!;
          if (group.length > 1) {
            final i = group.indexOf(t);
            scale = group.length == 2 ? .82 : .7;
            at += Offset((i % 2 - .5) * g.unit * .42,
                group.length == 2 ? 0 : (i ~/ 2 - .5) * g.unit * .36);
          }
        }
        if (canMove) {
          lift += _pulse.value * .22;
          final landing =
              GameEngine.destination(s.players, p, t, s.diceValue, s.customRules);
          if (landing != null) targets.add(_landingMark(g, g.pawn(t, landing), p.color));
        }

        final size = g.unit * 1.3 * scale;
        // Drawn once and then only moved, as some sets are finely detailed
        Widget pawn = RepaintBoundary(child: Pawn(color: p.color, size: size, outlined: true));
        if (canMove) {
          pawn = Semantics(
            button: true,
            label: tr('Move {color} pawn {n}',
                {'color': tr(p.colorName).toLowerCase(), 'n': t.id % 4 + 1}),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ref.read(gameProvider.notifier).selectToken(t.id),
              child: Padding(
                  padding: EdgeInsets.all(g.unit * .25),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.marigold
                                .withValues(alpha: .35 + .45 * _pulse.value),
                            blurRadius: g.unit * .5,
                            spreadRadius: g.unit * .05),
                      ],
                    ),
                    child: pawn,
                  )),
            ),
          );
        }
        final box = canMove ? size + g.unit * .5 : size;
        pawns.add((
          // Movable pawns go on top so they can always be tapped
          depth: at.dy + (motion != null ? 2 * g.size : canMove ? g.size : 0),
          child: Positioned(
            key: ValueKey('${p.index}-${t.id}'),
            left: at.dx - box / 2,
            // Feet on the middle of the square
            top: at.dy - box / 2 - size * .24 - lift * g.unit,
            child: pawn,
          ),
        ));
      }
    }
    pawns.sort((a, b) => a.depth.compareTo(b.depth));
    return Stack(
        clipBehavior: Clip.none,
        children: [...targets, for (final p in pawns) p.child]);
  }

  Widget _landingMark(BoardGeometry g, Offset at, Color color) {
    final d = g.unit * (.6 + .16 * _pulse.value);
    return Positioned(
      left: at.dx - d / 2,
      top: at.dy - d / 2,
      child: IgnorePointer(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: .25),
            border: Border.all(color: AppColors.ink, width: 2),
          ),
        ),
      ),
    );
  }

  PawnMotion? _motionOf(Token t) {
    if (!_travel.isAnimating) return null;
    for (final m in _motions) {
      if (m.playerIndex == t.playerIndex && m.tokenId == t.id) return m;
    }
    return null;
  }

  (Offset, double) _travelling(BoardGeometry g, Token t, PawnMotion m) {
    final now = _travel.duration! * _travel.value - m.start;
    final done = (now.inMicroseconds / m.length.inMicroseconds).clamp(0.0, 1.0);
    if (!m.hops) {
      // Back along the way it came, then a jump into the yard
      const run = .72;
      if (done < run) {
        final at = m.steps.first * (1 - Curves.easeInOutSine.transform(done / run));
        return (
          Offset.lerp(g.pawn(t, at.floor()), g.pawn(t, at.ceil()), at - at.floor())!,
          .12
        );
      }
      final k = (done - run) / (1 - run);
      return (Offset.lerp(g.pawn(t, 0), g.pawn(t, -1), Curves.easeOut.transform(k))!,
          sin(pi * k) * .9 + .12 * (1 - k));
    }
    final legs = m.steps.length - 1;
    final leg = min(legs - 1, (done * legs).floor());
    final k = done * legs - leg;
    return (
      Offset.lerp(g.pawn(t, m.steps[leg]), g.pawn(t, m.steps[leg + 1]),
          Curves.easeInOut.transform(k))!,
      sin(pi * k) * .55
    );
  }
}

/// The cloth itself. Drawn once per theme, in board squares.
class LudoBoardPainter extends CustomPainter {
  final BoardThemeData theme;
  final int turns;
  final bool showStars;
  const LudoBoardPainter({required this.theme, this.turns = 0, this.showStars = true});

  static const _yards = [(0.0, 0.0), (9.0, 0.0), (9.0, 9.0), (0.0, 9.0)];

  @override
  void paint(Canvas canvas, Size size) {
    const hem = BoardGeometry.hem;
    final u = size.width / (15 + hem * 2);
    final outer = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(u * .5));

    canvas.drawRRect(outer.shift(Offset(0, u * .28)),
        Paint()..color = const Color(0x59000000));
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(Offset.zero & size, Paint()..color = theme.hem);
    for (var side = 0; side < 4; side++) {
      canvas.save();
      canvas.translate(size.width / 2, size.width / 2);
      canvas.rotate(side * pi / 2);
      Weave.paint(
          canvas,
          Rect.fromLTWH(-size.width / 2 + u * hem, -size.width / 2 + u * .06,
              size.width - u * hem * 2, u * (hem - .12)),
          theme.threads);
      canvas.restore();
    }

    // Everything inside the hem is drawn in squares
    canvas.translate(size.width / 2, size.width / 2);
    canvas.rotate(-turns * pi / 2);
    canvas.scale(u);
    canvas.translate(-7.5, -7.5);
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 15, 15), Paint()..color = theme.cloth);
    _paintPath(canvas);
    for (var seat = 0; seat < 4; seat++) {
      _paintYard(canvas, seat);
    }
    _paintCentre(canvas);
    canvas.restore();
  }

  void _paintYard(Canvas canvas, int seat) {
    final color = BoardPaths.playerColors[seat];
    final (x, y) = _yards[seat];
    final yard = Rect.fromLTWH(x, y, 6, 6);
    canvas.drawRect(yard, Paint()..color = color);
    Weave.paint(
        canvas,
        yard.deflate(.14),
        [
          AppColors.darken(color, .16),
          AppColors.lighten(color, .16),
          AppColors.lighten(color, .42),
        ],
        rows: 12,
        // 49 threads puts a whole motif in the middle, so all sides match
        unit: 5.72 / 49);

    final panel = RRect.fromRectAndRadius(yard.deflate(.95), const Radius.circular(.7));
    canvas.drawRRect(panel.inflate(.12), Paint()..color = AppColors.darken(color, .3));
    canvas.drawRRect(panel, Paint()..color = theme.cloth);
    if (theme.emblem != null) {
      canvas.save();
      canvas.translate(yard.center.dx, yard.center.dy);
      canvas.rotate(turns * pi / 2); // upright, like the stars
      EmblemPainter.paint(canvas, theme.emblem!, Offset.zero, .52, theme.emblemColor);
      canvas.restore();
    }
    for (var pawn = 0; pawn < 4; pawn++) {
      final (row, col) = BoardGeometry.yardSpot(seat, pawn);
      final o = Offset(col, row);
      canvas.drawCircle(o, .62, Paint()..color = color.withValues(alpha: .22));
      canvas.drawCircle(
          o,
          .62,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = .09);
    }
  }

  void _paintPath(Canvas canvas) {
    final seam = Paint()
      ..color = theme.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = .045;
    // The path's grey lines don't show on every lane colour
    final laneSeam = Paint()
      ..color = const Color(0xB3FBFAF5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .06;
    Rect cell(List<int> c) => Rect.fromLTWH(c[1].toDouble(), c[0].toDouble(), 1, 1);

    for (final c in BoardPaths.mainPath) {
      canvas.drawRect(cell(c), seam);
    }
    for (var seat = 0; seat < 4; seat++) {
      final fill = Paint()..color = BoardPaths.playerColors[seat];
      final start = BoardPaths.mainPath[BoardPaths.playerStartIndex[seat]];
      canvas.drawRect(cell(start), fill);
      _paintArrow(canvas, cell(start).center, seat);
      for (final c in BoardPaths.homeColumns[seat]!.take(5)) {
        canvas.drawRect(cell(c), fill);
        canvas.drawRect(cell(c), laneSeam);
      }
    }
    if (showStars) {
      for (final i in BoardPaths.safePositions) {
        if (BoardPaths.playerStartIndex.contains(i)) continue;
        _paintStar(canvas, cell(BoardPaths.mainPath[i]).center);
      }
    }
  }

  /// Points along the track, showing which way pawns leave the yard.
  void _paintArrow(Canvas canvas, Offset at, int seat) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(seat * pi / 2);
    canvas.drawPath(
        Path()
          ..moveTo(-.18, -.26)
          ..lineTo(.2, 0)
          ..lineTo(-.18, .26),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = .14);
    canvas.restore();
  }

  void _paintStar(Canvas canvas, Offset at) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? .38 : .17;
      final a = i * pi / 5 - pi / 2;
      final p = Offset(cos(a) * r, sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    // Keep the star upright however the board is turned
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turns * pi / 2);
    canvas.drawPath(path..close(), Paint()..color = theme.mark);
    canvas.restore();
  }

  void _paintCentre(Canvas canvas) {
    const c = Offset(7.5, 7.5);
    const corners = [Offset(6, 9), Offset(6, 6), Offset(9, 6), Offset(9, 9)];
    for (var seat = 0; seat < 4; seat++) {
      final a = corners[seat], b = corners[(seat + 1) % 4];
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = BoardPaths.playerColors[seat]);
      canvas.drawPath(
          path,
          Paint()
            ..color = theme.cloth
            ..style = PaintingStyle.stroke
            ..strokeWidth = .06);
    }
  }

  @override
  bool shouldRepaint(LudoBoardPainter old) =>
      old.theme.id != theme.id || old.turns != turns || old.showStars != showStars;
}

/// The board on its own, for previews and artwork.
class BoardPreview extends StatelessWidget {
  final BoardThemeData theme;
  final PawnSet? pawns; // sets the board up mid-game when given
  const BoardPreview({super.key, required this.theme, this.pawns});

  static const _midGame = [
    [-1, -1, 8, 21],
    [-1, -1, -1, 4],
    [-1, -1, 16, 53],
    [-1, -1, -1, 30],
  ];

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: LudoBoardPainter(theme: theme, turns: 1),
            child: pawns == null ? null : LayoutBuilder(builder: (_, box) => _pieces(box.maxWidth)),
          ),
        ),
      );

  Widget _pieces(double width) {
    final g = BoardGeometry(width);
    final size = g.unit * 1.3;
    final spots = [
      for (var seat = 0; seat < 4; seat++)
        for (var i = 0; i < 4; i++)
          (seat, g.pawn(Token(id: i, playerIndex: seat), _midGame[seat][i]))
    ]..sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
    return Stack(clipBehavior: Clip.none, children: [
      for (final (seat, at) in spots)
        Positioned(
          left: at.dx - size / 2,
          top: at.dy - size * .74,
          child: Pawn(
              color: BoardPaths.playerColors[seat], size: size, set: pawns, outlined: true),
        ),
    ]);
  }
}
