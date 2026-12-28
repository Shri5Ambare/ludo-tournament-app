// lib/widgets/ui/weave.dart
import 'package:flutter/material.dart';

/// Stepped diamonds in the manner of Dhaka cloth, drawn thread by thread.
class Weave {
  static const int _tile = 12;

  /// Which thread (index into the colours) sits at a grid point, or null for
  /// the background.
  static int? threadAt(int col, int row, int rows) {
    final dx = (col % _tile - _tile ~/ 2).abs();
    final dy = (row - rows ~/ 2).abs();
    return switch (dx + dy) {
      0 => 2,
      1 || 2 => 0,
      4 => 1,
      6 => dx == 6 ? 2 : null,
      _ => null,
    };
  }

  /// Fills [rect] with bands of [rows] threads, repeated downwards.
  static void paint(Canvas canvas, Rect rect, List<Color> threads,
      {int rows = 7, double? unit}) {
    final u = unit ?? rect.height / rows;
    final cols = (rect.width / u).ceil();
    final lines = (rect.height / u).ceil();
    // Centre the pattern so both ends look the same
    final shift = _tile ~/ 2 - (cols ~/ 2) % _tile + _tile;
    final paths = List.generate(threads.length, (_) => Path());
    for (var r = 0; r < lines; r++) {
      for (var c = 0; c < cols; c++) {
        final t = threadAt(c + shift, r % rows, rows);
        if (t == null || t >= threads.length) continue;
        paths[t].addRect(
            // A hair of overlap hides the seams between threads
            Rect.fromLTWH(rect.left + c * u, rect.top + r * u, u * 1.06, u * 1.06));
      }
    }
    canvas.save();
    canvas.clipRect(rect);
    for (var i = 0; i < threads.length; i++) {
      canvas.drawPath(paths[i], Paint()..color = threads[i]);
    }
    canvas.restore();
  }
}

/// A strip of woven border.
class WeaveBand extends StatelessWidget {
  final double height;
  final Color background;
  final List<Color> threads;
  const WeaveBand({
    super.key,
    this.height = 14,
    this.background = const Color(0xFF8E1730),
    this.threads = const [Color(0xFFFFA42B), Color(0xFFFBFAF5), Color(0xFF11292D)],
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(double.infinity, height),
            painter: _BandPainter(background, threads),
          ),
        ),
      );
}

class _BandPainter extends CustomPainter {
  final Color background;
  final List<Color> threads;
  _BandPainter(this.background, this.threads);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    Weave.paint(canvas, Offset.zero & size, threads);
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.background != background || old.threads != threads;
}
