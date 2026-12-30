// lib/services/haptics.dart
import 'package:flutter/services.dart';

/// One vibration: pulses with a start time, a length (both in milliseconds)
/// and a strength from 1 to 255.
///
/// Pulses are at least 18 ms long, because the motors in cheaper phones don't
/// move for anything shorter.
enum Buzz {
  tap([(0, 18, 90)]),
  clock([(0, 18, 80)]),

  /// Follows the clatter in dice_roll.wav.
  roll([
    (0, 22, 150), (90, 20, 140), (150, 20, 110), (190, 20, 120), (240, 20, 130),
    (320, 20, 110), (360, 20, 90), (430, 18, 80), (530, 18, 70),
  ]),

  /// Follows the bounces in dice_throw.wav.
  throwDie([
    (0, 35, 220), (80, 30, 190), (150, 28, 180), (260, 28, 170), (410, 25, 150),
    (530, 22, 120), (610, 20, 100), (700, 20, 90), (760, 18, 70),
  ]),
  land([(0, 28, 170)]),
  six([(0, 28, 170), (110, 45, 220)]),
  noMove([(0, 18, 80), (120, 18, 60)]),
  yourTurn([(0, 25, 120), (120, 30, 160)]),
  pawnOut([(130, 40, 200)]),
  cut([(0, 90, 255), (150, 45, 170)]),
  home([(0, 25, 120), (110, 25, 170), (220, 45, 230)]),
  gateOpen([(0, 30, 160), (120, 25, 120), (260, 60, 230)]),
  coins([(0, 18, 90), (70, 18, 110), (140, 25, 150)]),
  win([
    (0, 25, 110), (150, 25, 130), (300, 25, 150), (450, 25, 170),
    (600, 25, 190), (750, 30, 210), (1000, 180, 255),
  ]),
  gameEnd([(0, 40, 120)]),

  // One tap per square, 150 ms apart like hop_1.wav to hop_6.wav
  hop1([(130, 20, 110)]),
  hop2([(130, 20, 110), (280, 20, 115)]),
  hop3([(130, 20, 110), (280, 20, 115), (430, 20, 120)]),
  hop4([(130, 20, 110), (280, 20, 115), (430, 20, 120), (580, 20, 125)]),
  hop5([
    (130, 20, 110), (280, 20, 115), (430, 20, 120), (580, 20, 125),
    (730, 20, 130),
  ]),
  hop6([
    (130, 20, 110), (280, 20, 115), (430, 20, 120), (580, 20, 125),
    (730, 20, 130), (880, 20, 135),
  ]);

  final List<(int at, int length, int strength)> pulses;
  const Buzz(this.pulses);

  static Buzz hops(int count) => const [hop1, hop2, hop3, hop4, hop5, hop6]
      .elementAt(count.clamp(1, 6) - 1);

  /// Android's form: how long each step lasts, and how strong it is (0 = still).
  (List<int> timings, List<int> strengths) get waveform {
    final timings = <int>[], strengths = <int>[];
    var now = 0;
    for (final (at, length, strength) in pulses) {
      timings.addAll([at - now, length]);
      strengths.addAll([0, strength]);
      now = at + length;
    }
    return (timings, strengths);
  }
}

/// Vibrates through MainActivity.kt. Flutter's own HapticFeedback does nothing
/// when the phone's touch feedback is off, and can't play a pattern.
class Haptics {
  static const channel = MethodChannel('ludo/haptics');

  Future<void> play(Buzz buzz) async {
    final (timings, strengths) = buzz.waveform;
    try {
      await channel.invokeMethod<void>(
          'play', {'timings': timings, 'strengths': strengths});
    } on MissingPluginException {
      await HapticFeedback.lightImpact(); // not Android
    } on PlatformException {
      // A phone that can't vibrate should never interrupt play
    }
  }
}
