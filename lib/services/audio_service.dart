// lib/services/audio_service.dart
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';

final audioServiceProvider = Provider<AudioService>((ref) {
  final audio = AudioService();
  ref.listen(settingsProvider, (_, s) {
    audio.soundEnabled = s.soundEnabled;
    audio.vibrationEnabled = s.vibrationEnabled;
  }, fireImmediately: true);
  ref.onDispose(audio.dispose);
  return audio;
});

/// Game sounds and vibration, both following the player's settings.
class AudioService {
  // Two players, so a landing sound doesn't cut off the hops before it
  final AudioPlayer _main = AudioPlayer();
  final AudioPlayer _accent = AudioPlayer();

  bool soundEnabled = true;
  bool vibrationEnabled = true;

  Future<void> playDiceRoll({bool fast = false}) {
    if (vibrationEnabled) HapticFeedback.mediumImpact();
    return _play(_main, fast ? 'dice_roll_fast' : 'dice_roll');
  }

  /// One wooden tap per square, timed to match Motion.hop.
  Future<void> playHops(int count, {bool fast = false}) =>
      _play(_main, '${fast ? 'hop_fast' : 'hop'}_${count.clamp(1, 6)}');

  Future<void> playTokenCut() {
    if (vibrationEnabled) HapticFeedback.heavyImpact();
    return _play(_accent, 'token_cut');
  }

  Future<void> playTokenHome() => _play(_accent, 'token_home');
  Future<void> playWin() => _play(_accent, 'game_win');
  Future<void> playButtonTap() => _play(_main, 'button_tap');

  Future<void> _play(AudioPlayer player, String name) async {
    if (!soundEnabled) return;
    try {
      await player.stop();
      await player.play(AssetSource('audio/$name.wav'));
    } catch (_) {
      // A missing sound should never interrupt play
    }
  }

  void dispose() {
    _main.dispose();
    _accent.dispose();
  }
}
